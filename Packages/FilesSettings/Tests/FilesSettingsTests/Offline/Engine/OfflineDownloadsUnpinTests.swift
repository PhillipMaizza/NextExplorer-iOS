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

/// Unpinning while a run is going: the run stops, the root goes, and what is still pinned syncs again.
@Suite(.isolatedDependencies)
@MainActor
struct OfflineDownloadsUnpinTests: OfflineDownloadsTestSupport {
    private enum Constants {
        static let rootA = "A"
        static let rootB = "B"
        static let rootC = "C"
    }

    private nonisolated let online = ConnectivityClient(isOnline: { true }, events: { AsyncStream { _ in } })

    private final class StoppableBrowse: Sendable {
        let started: AsyncStream<Void>
        let startedContinuation: AsyncStream<Void>.Continuation
        let gate = AsyncGate()
        let calls = LockIsolated(0)
        let wasCancelled = LockIsolated(false)
        let listedAfterCancel = LockIsolated<[String]>([])

        init() {
            (started, startedContinuation) = AsyncStream<Void>.makeStream()
        }
    }

    private func installStoppableBrowse(_ deps: inout DependencyValues, _ stop: StoppableBrowse) {
        deps.filesClient.browse = { [self] _, path in
            let call = stop.calls.withValue { value -> Int in
                value += 1
                return value
            }
            if call == 1 {
                stop.startedContinuation.yield()
                do {
                    try await stop.gate.wait()
                } catch {
                    stop.wasCancelled.setValue(true)
                    throw error
                }
            }
            if stop.wasCancelled.value {
                stop.listedAfterCancel.withValue { $0.append(path) }
            }
            return listing([], path: path)
        }
    }

    @Test
    func unpinningWhileARunIsActiveStopsItDropsTheRootAndSyncsTheRest() async {
        let stop = StoppableBrowse()
        let offline = pinnedStore([Constants.rootA, Constants.rootB])
        let run = makeRun(
            offline: offline,
            browse: { _ in throw FilesClientError.offline },
            configure: { [self] in
                $0.connectivity = online
                installStoppableBrowse(&$0, stop)
            }
        )

        let task = run.store.send(.resyncButtonTapped)
        var iterator = stop.started.makeAsyncIterator()
        _ = await iterator.next()
        await run.store.send(.unpinButtonTapped(path: Constants.rootA)).finish()
        await task.finish()

        #expect(stop.wasCancelled.value)
        #expect(offline.pinnedRoots().map(\.path) == [Constants.rootB])
        #expect(stop.listedAfterCancel.value == [Constants.rootB], "only the root still pinned syncs again")
        #expect(run.phase == .idle, "nothing new to fetch, so the sync ends without a status")
    }

    @Test
    func unpinningWhenNothingRunsDoesNotStartASync() async {
        let calls = LockIsolated(0)
        let offline = pinnedStore([Constants.rootA, Constants.rootB])
        let run = makeRun(
            offline: offline,
            browse: { path in
                calls.withValue { $0 += 1 }
                return BrowseResult(
                    items: [],
                    access: FileAccess(
                        canRead: true,
                        canWrite: true,
                        canUpload: true,
                        canDelete: true,
                        canShare: false,
                        canDownload: true
                    ),
                    path: path
                )
            },
            configure: { [self] in $0.connectivity = online }
        )

        await run.store.send(.unpinButtonTapped(path: Constants.rootA)).finish()

        #expect(calls.value == 0)
        #expect(offline.pinnedRoots().map(\.path) == [Constants.rootB])
        #expect(run.phase == .idle)
    }

    @Test
    func aSyncWithNothingPinnedStillDropsLeftoverCopies() async {
        let reconciles = LockIsolated(0)
        var offline = OfflineFileStore.inMemory()
        offline.reconcile = { reconciles.withValue { $0 += 1 } }
        let run = makeRun(
            offline: offline,
            browse: { _ in throw FilesClientError.offline },
            configure: { [self] in $0.connectivity = online }
        )

        await run.store.send(.autoSync(force: true)).finish()

        #expect(reconciles.value == 1)
    }

    @Test
    func rootsRemovedElsewhereStopTheRunThatStillHoldsThem() async {
        let stop = StoppableBrowse()
        let offline = pinnedStore([Constants.rootA, Constants.rootB])
        let run = makeRun(
            offline: offline,
            browse: { _ in throw FilesClientError.offline },
            configure: { [self] in
                $0.connectivity = online
                installStoppableBrowse(&$0, stop)
            }
        )

        let task = run.store.send(.resyncButtonTapped)
        var iterator = stop.started.makeAsyncIterator()
        _ = await iterator.next()
        offline.removeRoot(Constants.rootA)
        await run.store.send(.pinnedRootsRemoved).finish()
        await task.finish()

        #expect(stop.wasCancelled.value)
        #expect(stop.listedAfterCancel.value == [Constants.rootB])
    }

    @Test
    func aPinTappedWhileAnotherRunStartsKeepsBothPins() async {
        let (started, startedContinuation) = AsyncStream<Void>.makeStream()
        let gate = AsyncGate()
        let calls = LockIsolated(0)
        let offline = OfflineFileStore.inMemory()
        let state = freshState()
        let run = makeRun(
            state,
            offline: offline,
            browse: { _ in throw FilesClientError.offline },
            configure: { [self] in
                $0.connectivity = online
                $0.filesClient.browse = { [self] _, path in
                    let call = calls.withValue { value -> Int in
                        value += 1
                        return value
                    }
                    if call == 1 {
                        startedContinuation.yield()
                        try? await gate.wait()
                    }
                    return listing([], path: path)
                }
            }
        )

        let first = run.store.send(.startDownload([folder(Constants.rootA)]))
        var iterator = started.makeAsyncIterator()
        _ = await iterator.next()
        await run.store.send(.startDownload([folder(Constants.rootB)])).finish()
        await first.finish()

        #expect(offline.pinnedRoots().map(\.path) == [Constants.rootA, Constants.rootB])
    }

    @Test("A folder taken off just before a pin or its undo is saved stays off", arguments: [false, true])
    func aFolderTakenOffMeanwhileStaysOff(isUndone: Bool) async {
        let base = OfflineFileStore.inMemory()
        base.setPinnedRoots([Constants.rootA, Constants.rootC].map { OfflinePinnedRoot(path: $0, isDirectory: true) })
        var offline = base
        offline.updatePinnedRoots = { change in
            base.removeRoot(Constants.rootA)
            return base.updatePinnedRoots(change)
        }
        let run = makeRun(offline: offline, browse: { [self] in listing([], path: $0) })

        if isUndone {
            await run.store.send(.insufficientSpace(newPins: [Constants.rootC])).finish()
        } else {
            await run.store.send(.startDownload([folder(Constants.rootB)])).finish()
        }

        #expect(!base.pinnedRoots().map(\.path).contains(Constants.rootA))
    }

    @Test
    func mergingKeepsTheOrderTheRootsWerePinnedIn() {
        let existing = [Constants.rootB, Constants.rootA].map { OfflinePinnedRoot(path: $0, isDirectory: true) }
        let adding = [
            OfflinePinnedRoot(path: Constants.rootC, isDirectory: true),
            OfflinePinnedRoot(path: Constants.rootA, isDirectory: false),
        ]

        let merged = OfflineDownloadsFeature.mergedRoots(existing: existing, adding: adding)

        #expect(merged.map(\.path) == [Constants.rootB, Constants.rootA, Constants.rootC])
        #expect(merged[1].isDirectory == false, "re pinning replaces the entry in place")
    }

    @Test("Pinning a folder again keeps all of it, dropping what was taken off inside it")
    func repinningAFolderClearsItsExclusions() {
        let existing = [
            OfflinePinnedRoot(path: Constants.rootA, isDirectory: true, excludedPaths: [Constants.rootB]),
        ]
        let adding = [OfflinePinnedRoot(path: Constants.rootA, isDirectory: true)]

        #expect(OfflineDownloadsFeature.mergedRoots(existing: existing, adding: adding) == adding)
    }

    @Test("Taking the only folder off while it downloads ends the run and forgets the interruption")
    func unpinningTheOnlyRootWhileItDownloadsEndsTheRun() async {
        let gate = AsyncGate()
        let (started, startedContinuation) = AsyncStream<Void>.makeStream()
        let offline = OfflineFileStore.inMemory()
        let run = makeRun(
            offline: offline,
            browse: { [self] path in listing([file(TestFile.aText, path: path)], path: path) },
            download: { _ in
                startedContinuation.yield()
                try await gate.wait()
                return URL(fileURLWithPath: "/")
            },
            configure: { [self] in $0.connectivity = online }
        )

        let task = run.store.send(.startDownload([folder(Constants.rootA)]))
        var iterator = started.makeAsyncIterator()
        _ = await iterator.next()
        await run.store.send(.unpinButtonTapped(path: Constants.rootA)).finish()
        await task.finish()

        #expect(offline.pinnedRoots().isEmpty)
        #expect(run.phase == .idle)
        #expect(!offline.wasInterrupted())
    }

    @Test("Retrying after the only folder did not fit ends the run instead of preparing for good")
    func retryingWithNothingPinnedEndsTheRun() async {
        let run = makeRun(
            browse: { [self] path in listing([file(TestFile.aText, path: path)], path: path) },
            configure: { [self] in
                $0.connectivity = online
                $0.deviceStorage.freeBytes = { 0 }
            }
        )

        await run.store.send(.startDownload([folder(Constants.rootA)])).finish()
        #expect(run.phase == .failed(L10n.Offline.selectionInsufficientSpace))
        await run.store.send(.resyncButtonTapped).finish()

        #expect(run.phase == .idle)
    }

    @Test("Keeping a second folder while the first downloads finishes both")
    func startingASecondDownloadKeepsTheFirst() async {
        let (started, startedContinuation) = AsyncStream<Void>.makeStream()
        let offline = OfflineFileStore.inMemory()
        let calls = LockIsolated(0)
        let downloaded = LockIsolated<[String]>([])
        let run = makeRun(
            offline: offline,
            browse: { [self] path in listing([file(TestFile.aText, path: path)], path: path) },
            download: { item in
                let call = calls.withValue { value -> Int in
                    value += 1
                    return value
                }
                if call == 1 {
                    startedContinuation.yield()
                    try await suspendUntilCancelled()
                }
                downloaded.withValue { $0.append(item.path) }
                return URL(fileURLWithPath: "/")
            },
            configure: { [self] in $0.connectivity = online }
        )

        let task = run.store.send(.startDownload([folder(Constants.rootA)]))
        var iterator = started.makeAsyncIterator()
        _ = await iterator.next()
        await run.store.send(.startDownload([folder(Constants.rootB)])).finish()
        await task.finish()

        #expect(run.phase == .completed)
        #expect(offline.pinnedRoots().map(\.path) == [Constants.rootA, Constants.rootB])
        #expect(downloaded.value.sorted() == [Constants.rootA, Constants.rootB])
    }

    @Test("A second folder that does not fit is let go, and the first stays kept")
    func aSecondFolderThatDoesNotFitKeepsTheFirst() async {
        let (started, startedContinuation) = AsyncStream<Void>.makeStream()
        let offline = OfflineFileStore.inMemory()
        let freeBytes = LockIsolated<Int64>(.max)
        let run = makeRun(
            offline: offline,
            browse: { [self] path in listing([file(TestFile.aText, path: path)], path: path) },
            download: { _ in
                startedContinuation.yield()
                try await suspendUntilCancelled()
                return URL(fileURLWithPath: "/")
            },
            configure: { [self] in
                $0.connectivity = online
                $0.deviceStorage.freeBytes = { freeBytes.value }
            }
        )

        let task = run.store.send(.startDownload([folder(Constants.rootA)]))
        var iterator = started.makeAsyncIterator()
        _ = await iterator.next()
        freeBytes.setValue(0)
        await run.store.send(.startDownload([folder(Constants.rootB)])).finish()
        await task.finish()

        #expect(run.phase == .failed(L10n.Offline.selectionInsufficientSpace))
        #expect(offline.pinnedRoots().map(\.path) == [Constants.rootA])
    }
}
