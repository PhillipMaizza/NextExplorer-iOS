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

extension OfflineDownloadsRunTests {
    @Test
    func cancellingAFreshDownloadRollsBackItsNewlyAddedPins() async {
        let offline = OfflineFileStore.inMemory()
        let startedStream = AsyncStream<Void>.makeStream()
        let run = makeRun(
            offline: offline,
            browse: { [self] path in listing([file(TestFile.aText, path: "A", size: 10)], path: path) },
            download: { item in
                startedStream.continuation.yield()
                try await suspendUntilCancelled()
                return URL(fileURLWithPath: "/tmp/\(item.name)")
            }
        )

        let task = run.store.send(.startDownload([folder("A")]))
        var iterator = startedStream.stream.makeAsyncIterator()
        _ = await iterator.next()
        #expect(offline.pinnedRoots() == [OfflinePinnedRoot(path: "A", isDirectory: true)])

        await run.store.send(.cancelButtonTapped).finish()
        await task.finish()
        #expect(offline.pinnedRoots().isEmpty)
        #expect(run.phase == .idle)
        #expect(offline.wasInterrupted() == false)
    }

    @Test
    func cancellingKeepsPinsThatWereAlreadyThereBeforeTheRun() async {
        let offline = pinnedStore(["Old"])
        let startedStream = AsyncStream<Void>.makeStream()
        let run = makeRun(
            offline: offline,
            browse: { [self] path in listing([file(TestFile.aText, path: path)], path: path) },
            download: { _ in
                startedStream.continuation.yield()
                try await suspendUntilCancelled()
                return URL(fileURLWithPath: TestPath.tmpAText)
            }
        )

        let task = run.store.send(.startDownload([folder("New")]))
        var iterator = startedStream.stream.makeAsyncIterator()
        _ = await iterator.next()

        await run.store.send(.cancelButtonTapped).finish()
        await task.finish()

        #expect(offline.pinnedRoots() == [OfflinePinnedRoot(path: "Old", isDirectory: true)])
    }

    @Test
    func startDownloadWithNoRootsIsANoOp() async {
        let store = makeStore(hold: BrowseHold(), browse: { [self] path in listing([], path: path) })

        await store.send(.startDownload([]))
        #expect(store.state.progress.phase == .idle)
    }

    @Test
    func anUnreadableSubfolderIsSkippedNotFatal() async {
        let downloaded = LockIsolated<[String]>([])
        let run = makeRun(
            browse: { [self] path in
                switch path {
                case "A": listing([file(TestFile.aText, path: "A", size: 10), folder("Locked", path: "A")], path: path)
                case "A/Locked": throw FilesClientError.forbidden(message: nil)
                default: listing([], path: path)
                }
            },
            download: { item in
                downloaded.withValue { $0.append(item.id) }
                return URL(fileURLWithPath: "/tmp/\(item.name)")
            }
        )

        await run.store.send(.startDownload([folder("A")])).finish()

        #expect(run.phase == .completed)
        #expect(downloaded.value == [TestPath.upperAAText])
    }

    @Test
    func aPinnedRootThatCannotBeListedWaitsForNetworkInsteadOfCompleting() async {
        let offline = OfflineFileStore.inMemory()
        let hold = BrowseHold()
        let store = makeStore(hold: hold, offline: offline, browse: { _ in throw FilesClientError.offline })

        await start(store, [folder("A")], hold: hold, pendingPins: ["A"])
        await store.receive(\.waitingForNetwork) {
            $0.pendingPinPaths = []
            $0.$progress.withLock { $0.phase = .waitingForNetwork }
        }
        await store.receive(\.delegate.runChanged)

        #expect(offline.pinnedRoots() == [OfflinePinnedRoot(path: "A", isDirectory: true)])
        #expect(offline.wasInterrupted() == false)
    }
}
