import Combine
import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesSettings
import FilesSettingsTestSupport
import FilesSupportTestSupport
import Foundation
import Localization
import NetworkClient
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct OfflineDownloadsRunTests: OfflineDownloadsTestSupport {
    @Test
    func theRunActionsAdvanceTheSharedProgressAndALateSnapshotNeverLowersIt() async {
        let store = makeStore(hold: BrowseHold(), browse: { [self] path in listing([], path: path) })

        await store.send(.prepared(fileCount: 3)) {
            $0.$progress.withLock {
                $0.phase = .downloading
                $0.filesTotal = 3
                $0.downloadStartedAt = MockDate.date
            }
        }
        await store.receive(\.delegate.runChanged)
        await store
            .send(.willDownload(name: TestFile.aText)) { $0.$progress.withLock { $0.currentName = TestFile.aText } }
        await store.send(.progressed(filesDone: 1, unitsDone: 1.5)) {
            $0.$progress.withLock {
                $0.filesDone = 1
                $0.unitsDone = 1.5
            }
        }
        // An out of order snapshot from a concurrent task must not move the bar back.
        await store.send(.progressed(filesDone: 0, unitsDone: 1.0))
        #expect(store.state.progress.currentFileNumber == 2)
        #expect(store.state.progress.fractionComplete == 0.5)

        await store.send(.completed) {
            $0.$progress.withLock {
                $0.phase = .completed
                $0.currentName = ""
            }
        }
        await store.receive(\.delegate.runChanged)
        #expect(store.state.progress.fractionComplete == 1)
    }

    @Test
    func aFailureKeepsThePinsAndClearsTheInterruptedMarker() async {
        let offline = pinnedStore(["A"])
        offline.setInterrupted(true)
        var state = freshState()
        state.pendingPinPaths = ["A"]
        let store = makeStore(
            state,
            hold: BrowseHold(),
            offline: offline,
            browse: { [self] path in listing([], path: path) }
        )

        await store.send(.failed(TestFailure.capitalBoom)) {
            $0.pendingPinPaths = []
            $0.$progress.withLock { $0.phase = .failed(TestFailure.capitalBoom) }
        }
        await store.receive(\.delegate.runChanged)

        #expect(offline.wasInterrupted() == false)
        #expect(offline.pinnedRoots() == [OfflinePinnedRoot(path: "A", isDirectory: true)])
        #expect(!store.state.progress.isActive)
    }

    @Test
    func startDownloadWalksTheTreeDownloadsEveryFileAndPinsTheRoot() async {
        let offline = OfflineFileStore.inMemory()
        let downloaded = LockIsolated<[String]>([])
        let flushes = LockIsolated(0)
        let run = makeRun(
            offline: offline,
            browse: { [self] path in
                switch path {
                case "A": listing([file(TestFile.aText, path: "A", size: 10), folder("B", path: "A")], path: path)
                case TestPath.nestedLetters: listing(
                        [file(TestFile.bText, path: TestPath.nestedLetters, size: 20)],
                        path: path
                    )
                default: listing([], path: path)
                }
            },
            download: { item in
                downloaded.withValue { $0.append(item.id) }
                return URL(fileURLWithPath: "/tmp/\(item.name)")
            },
            configure: { $0.filesClient.flushDownloadConnections = { flushes.withValue { $0 += 1 } } }
        )

        await run.store.send(.startDownload([folder("A")])).finish()

        #expect(run.progress.wrappedValue.phase == .completed)
        #expect(run.progress.wrappedValue.filesTotal == 2)
        #expect(run.progress.wrappedValue.filesDone == 2)
        #expect(run.progress.wrappedValue.fractionComplete == 1)
        #expect(run.progress.wrappedValue.currentName == "")
        #expect(downloaded.value == [TestPath.upperAAText, "A/B/b.txt"])
        #expect(flushes.value == 1)
        #expect(offline.pinnedRoots() == [OfflinePinnedRoot(path: "A", isDirectory: true)])
        #expect(offline.wasInterrupted() == false)
    }

    @Test
    func pinningAFolderKeepsTheListingOfEveryFolderInsideIt() async {
        let offline = OfflineFileStore.inMemory()
        let run = makeRun(
            offline: offline,
            browse: { [self] path in
                switch path {
                case "A": listing([file(TestFile.aText, path: "A", size: 10), folder("B", path: "A")], path: path)
                case TestPath.nestedLetters: listing(
                        [file(TestFile.bText, path: TestPath.nestedLetters, size: 20)],
                        path: path
                    )
                default: listing([], path: path)
                }
            }
        )

        await run.store.send(.startDownload([folder("A")])).finish()

        #expect(offline.listing("A")?.items.map(\.id) == [TestPath.upperAAText, TestPath.nestedLetters])
        #expect(offline.listing(TestPath.nestedLetters)?.items.map(\.id) == ["A/B/b.txt"])
        #expect(offline.listing("A")?.fetchedAt == MockDate.date)
        #expect(offline.listing(TestFolder.capitalOther) == nil)
    }

    @Test("A file kept on its own downloads again only when the server's copy changed", arguments: [5, 6] as [Int64])
    func aKeptFileIsComparedWithTheServer(serverSize: Int64) async {
        let kept = file(TestFile.aText, path: "A", size: 5)
        let served = file(TestFile.aText, path: "A", size: serverSize)
        var offline = OfflineFileStore.inMemory()
        offline.setPinnedRoots([OfflinePinnedRoot(path: kept.id, isDirectory: false)])
        offline.localURL = { $0 == kept ? URL(fileURLWithPath: TestPath.tmpAText) : nil }
        let downloaded = LockIsolated<[FileItem]>([])
        let run = makeRun(
            offline: offline,
            browse: { [self] path in listing([served, file(TestFile.bText, path: "A")], path: path) },
            download: { item in
                downloaded.withValue { $0.append(item) }
                return URL(fileURLWithPath: TestPath.tmpAText)
            }
        )

        await run.store.send(.autoSync(force: true)).finish()

        #expect(downloaded.value == (served == kept ? [] : [served]))
        #expect(offline.listing("A") == nil)
    }

    @Test
    func resyncReDownloadsThePinnedRoots() async {
        let offline = pinnedStore(["A"])
        let downloaded = LockIsolated<[String]>([])
        let run = makeRun(
            offline: offline,
            browse: { [self] path in
                listing(path == "A" ? [file(TestFile.aText, path: "A", size: 5)] : [], path: path)
            },
            download: { item in
                downloaded.withValue { $0.append(item.id) }
                return URL(fileURLWithPath: "/tmp/\(item.name)")
            }
        )

        await run.store.send(.resyncButtonTapped).finish()

        #expect(run.phase == .completed)
        #expect(downloaded.value == [TestPath.upperAAText])
        #expect(offline.lastAutoSyncAt() == MockDate.date)
    }

    @Test
    func autoSyncDownloadsOnlyTheNewFilesInPinnedFolders() async {
        let offline = OfflineFileStore.inMemory(localURLs: ["A/old.txt": URL(fileURLWithPath: "/tmp/old.txt")])
        offline.setPinnedRoots([OfflinePinnedRoot(path: "A", isDirectory: true)])
        let downloaded = LockIsolated<[String]>([])
        let run = makeRun(
            offline: offline,
            browse: { [self] path in
                listing(
                    path == "A" ? [file(TestFile.oldText, path: "A"), file(TestFile.newText, path: "A")] : [],
                    path: path
                )
            },
            download: { item in
                downloaded.withValue { $0.append(item.id) }
                return URL(fileURLWithPath: "/tmp/\(item.name)")
            }
        )

        await run.store.send(.autoSync(force: false)).finish()

        #expect(downloaded.value == [TestPath.newTextInA]) // old.txt already offline, skipped
        #expect(run.progress.wrappedValue.filesTotal == 1)
        #expect(run.phase == .completed)
    }

    @Test
    func autoSyncIsThrottledButAForcedSyncBypassesIt() async {
        let offline = pinnedStore(["A"])
        offline.setLastAutoSyncAt(MockDate.date)
        let downloaded = LockIsolated<[String]>([])
        let run = makeRun(
            offline: offline,
            browse: { [self] path in listing(path == "A" ? [file(TestFile.newText, path: "A")] : [], path: path) },
            download: { item in
                downloaded.withValue { $0.append(item.id) }
                return URL(fileURLWithPath: "/tmp/\(item.name)")
            },
            configure: { $0.date = .constant(MockDate.date.addingTimeInterval(100)) } // under the 300s throttle
        )

        // Throttled: too soon since the last sync, so nothing runs.
        await run.store.send(.autoSync(force: false)).finish()
        #expect(downloaded.value.isEmpty)
        #expect(run.phase == .idle)

        // Forced (a reconnect): runs regardless of the throttle.
        await run.store.send(.autoSync(force: true)).finish()
        #expect(downloaded.value == [TestPath.newTextInA])
        #expect(run.phase == .completed)
    }

    @Test
    func autoSyncRunsOnceTheThrottleHasPassed() async {
        let offline = pinnedStore(["A"])
        offline.setLastAutoSyncAt(MockDate.date)
        let run = makeRun(
            offline: offline,
            browse: { [self] path in listing(path == "A" ? [file(TestFile.newText, path: "A")] : [], path: path) },
            configure: { $0.date = .constant(MockDate.date.addingTimeInterval(301)) }
        )

        await run.store.send(.autoSync(force: false)).finish()

        #expect(run.phase == .completed)
        #expect(offline.lastAutoSyncAt() == MockDate.date.addingTimeInterval(301))
    }

    @Test
    func theInterruptedMarkerIsSetWhileDownloadingAndClearsWhenItCompletes() async {
        let offline = OfflineFileStore.inMemory()
        let downloadGate = AsyncGate()
        let startedStream = AsyncStream<Void>.makeStream()
        let run = makeRun(
            offline: offline,
            browse: { [self] path in listing([file(TestFile.aText, path: "A")], path: path) },
            download: { _ in
                startedStream.continuation.yield()
                try await downloadGate.wait()
                return URL(fileURLWithPath: TestPath.tmpAText)
            }
        )

        let task = run.store.send(.startDownload([folder("A")]))
        var iterator = startedStream.stream.makeAsyncIterator()
        _ = await iterator.next()

        #expect(run.phase == .downloading)
        // The name reaches state through the progress stream, so it can land just after the
        // download starts. The publisher replays the current value, so this wait cannot miss it.
        for await progress in run.progress.publisher.values where progress.currentName == TestFile.aText {
            break
        }
        #expect(offline.wasInterrupted())

        downloadGate.open()
        await task.finish()
        #expect(run.phase == .completed)
        #expect(offline.wasInterrupted() == false)
    }

    @Test
    func aFailedFileStaysPendingButStillAdvancesTheBar() async {
        let run = makeRun(
            offline: pinnedStore(["A"]),
            browse: { [self] path in listing(
                [file(TestFile.aText, path: "A"), file(TestFile.bText, path: "A")],
                path: path
            ) },
            download: { item in
                if item.name == TestFile.aText {
                    throw FilesClientError.timedOut
                }
                return URL(fileURLWithPath: "/tmp/\(item.name)")
            }
        )

        await run.store.send(.resyncButtonTapped).finish()

        #expect(run.phase == .failed(L10n.Offline.downloadFailed))
        #expect(run.progress.wrappedValue.filesDone == 1)
        #expect(run.progress.wrappedValue.unitsDone == 2)
    }

    @Test
    func autoSyncStaysSilentWhenNothingIsNew() async {
        let offline = OfflineFileStore
            .inMemory(localURLs: [TestPath.upperAAText: URL(fileURLWithPath: TestPath.tmpAText)])
        offline.setPinnedRoots([OfflinePinnedRoot(path: "A", isDirectory: true)])
        let run = makeRun(
            offline: offline,
            browse: { [self] path in listing(path == "A" ? [file(TestFile.aText, path: "A")] : [], path: path) }
        )

        await run.store.send(.autoSync(force: false)).finish()

        #expect(run.phase == .idle)
        #expect(offline.lastAutoSyncAt() == MockDate.date)
    }
}
