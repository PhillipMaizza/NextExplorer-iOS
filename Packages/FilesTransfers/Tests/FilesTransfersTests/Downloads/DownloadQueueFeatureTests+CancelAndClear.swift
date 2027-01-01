import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSettings
@testable import FilesTransfers
import Foundation
import Localization
import NetworkClient
import Testing
import TestUtils

extension DownloadQueueFeatureTests {
    @Test
    func cancelAllStopsTheTransferAndClearsTheQueue() async {
        let started = AsyncStream<Void>.makeStream()
        let store = makeStore {
            $0.filesClient.downloadItem = { _, _, _ in
                started.continuation.yield()
                try await suspendUntilCancelled()
                return URL(fileURLWithPath: TestPath.tmpNever)
            }
            $0.localDownloadStore.save = { _, _, _ in
                Issue.record("a cancelled download must never be saved")
                return URL(fileURLWithPath: "/tmp/x")
            }
        }

        await store.send(.enqueue([file(TestFile.movie), file("other.mkv")])) {
            $0.jobs = [
                Job(id: UUID(0), item: file(TestFile.movie), status: .queued),
                Job(id: UUID(1), item: file("other.mkv"), status: .queued),
            ]
        }
        await receiveStart(store, id: 0)
        var iterator = started.stream.makeAsyncIterator()
        await iterator.next()

        await store.send(.cancelAllButtonTapped) { $0.jobs = [] }

        await store.receive(\.delegate.queueEmptied)
        await store.finish()
        #expect(store.state.isBarVisible == false)
    }

    @Test("Cancel all asks first: keeping on leaves the queue alone, confirming empties it")
    func cancelAllAsksFirst() async {
        var state = DownloadQueueFeature.State(serverURL: serverURL)
        state.jobs = [Job(id: UUID(0), item: file(TestFile.aMKV), status: .running)]
        let store = makeStore(state)

        await store.send(.cancelAllQuestionRequested) { $0.question = .cancelAll }
        await store.send(.cancelAllQuestionDismissed) { $0.question = nil }
        await store.send(.cancelAllQuestionRequested) { $0.question = .cancelAll }
        await store.send(.cancelAllButtonTapped) {
            $0.question = nil
            $0.jobs = []
        }
        await store.receive(\.delegate.queueEmptied)
        await store.finish()
    }

    @Test
    func cancellingTheLastPendingDownloadAfterSomeSavedStillReportsTheSavedItems() async {
        var state = DownloadQueueFeature.State(serverURL: serverURL)
        state.jobs = [
            Job(id: UUID(0), item: file(TestFile.aMKV), status: .completed),
            Job(id: UUID(1), item: file(TestFile.bMKV), status: .running),
        ]
        let store = makeStore(state)

        await store.send(.cancelJobButtonTapped(id: UUID(1))) { $0.jobs.remove(id: UUID(1)) }
        await store.receive(\.startNextIfIdle)
        await store.receive(.delegate(.queueFinished(Summary(savedCount: 1, failedCount: 0))))
    }

    @Test
    func cancellingADownloadWhileOthersAreStillQueuedDoesNotAnnounceTheQueueFinished() async {
        var state = DownloadQueueFeature.State(serverURL: serverURL)
        state.jobs = [
            Job(id: UUID(0), item: file(TestFile.aMKV), status: .completed),
            Job(id: UUID(1), item: file(TestFile.bMKV), status: .running),
            Job(id: UUID(2), item: file("c.mkv"), status: .queued),
        ]
        let store = makeStore(state) {
            $0.filesClient.downloadItem = { _, _, _ in
                try await suspendUntilCancelled()
                return URL(fileURLWithPath: TestPath.tmpNever)
            }
        }

        await store.send(.cancelJobButtonTapped(id: UUID(1))) { $0.jobs.remove(id: UUID(1)) }
        await receiveStart(store, id: 2)
        await store.send(.cancelAllButtonTapped) { $0.jobs = [] }
        await store.receive(.delegate(.queueFinished(Summary(savedCount: 1, failedCount: 0))))
        await store.receive(\.delegate.queueEmptied)
        await store.finish()
    }

    @Test
    func clearCompletedKeepsFailedDownloads() async {
        var state = DownloadQueueFeature.State(serverURL: serverURL)
        let failed = Job(id: UUID(1), item: file(TestFile.bMKV), status: .failed(TestFailure.boom))
        state.jobs = [Job(id: UUID(0), item: file(TestFile.aMKV), status: .completed), failed]
        let store = makeStore(state)

        await store.send(.clearCompletedButtonTapped) { $0.jobs = [failed] }
    }

    @Test
    func cancelAllAfterSomeSavedReportsThemButClearingAFinishedQueueDoesNot() async {
        var state = DownloadQueueFeature.State(serverURL: serverURL)
        state.jobs = [
            Job(id: UUID(0), item: file(TestFile.aMKV), status: .completed),
            Job(id: UUID(1), item: file(TestFile.bMKV), status: .running),
        ]
        let store = makeStore(state)
        await store.send(.cancelAllButtonTapped) { $0.jobs = [] }
        await store.receive(.delegate(.queueFinished(Summary(savedCount: 1, failedCount: 0))))
        await store.receive(\.delegate.queueEmptied)

        var finished = DownloadQueueFeature.State(serverURL: serverURL)
        finished.jobs = [Job(id: UUID(2), item: file("c.mkv"), status: .completed)]
        let finishedStore = makeStore(finished)
        await finishedStore.send(.cancelAllButtonTapped) { $0.jobs = [] }
        await finishedStore.receive(\.delegate.queueEmptied)
    }

    @Test
    func aFolderIsSavedAsAZipNamedAfterIt() {
        let job = DownloadQueueFeature.DownloadJob(id: UUID(0), item: folder("Holiday 2026"), status: .queued)
        #expect(job.fileName == "Holiday 2026.zip")
        let fileJob = DownloadQueueFeature.DownloadJob(id: UUID(1), item: file(SampleName.clipMP4), status: .queued)
        #expect(fileJob.fileName == SampleName.clipMP4)
    }

    @Test("A file kept on the device is saved from that copy, with no download")
    func aKeptFileSavesFromItsCopy() async {
        let kept = file(SampleName.notesText)
        let downloads = LockIsolated(0)
        let keptURL = temporaryFile()
        let copied = LockIsolated<[URL]>([])
        let store = makeStore {
            $0.offlineFileStore = .inMemory(localURLs: [kept.id: keptURL])
            $0.sessionScratchStore.copy = { url in
                copied.withValue { $0.append(url) }
                return url
            }
            $0.filesClient.downloadItem = { _, _, _ in
                downloads.withValue { $0 += 1 }
                throw FilesClientError.offline
            }
        }

        await store.send(.enqueue([kept])) {
            $0.jobs = [Job(id: UUID(0), item: kept, status: .queued)]
        }
        await receiveStart(store, id: 0)
        var summary = Summary(savedCount: 1, failedCount: 0)
        await store.receive(\.downloadResponse) {
            $0.jobs[id: UUID(0)]?.status = .completed
            #if os(iOS)
                let staged = URL(fileURLWithPath: "/staged/\(kept.name)")
                $0.jobs[id: UUID(0)]?.savedURL = staged
                summary.exportURLs = [staged]
            #endif
        }
        await store.receive(.delegate(.itemSaved))
        await store.receive(.delegate(.queueFinished(summary)))

        #expect(downloads.value == 0)
        #expect(copied.value == [keptURL])
    }
}
