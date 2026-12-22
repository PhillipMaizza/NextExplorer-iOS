import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesTransfers
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct UploadsCancelAndClearTests: UploadsTestSupport {
    typealias Job = UploadsFeature.UploadJob

    let uploadCalls = LockIsolated<[UploadCall]>([])
    let discarded = LockIsolated<[URL]>([])
    let sweeps = LockIsolated(0)

    @Test
    func cancellingTheActiveJobAdvancesToTheNext() async {
        let store = makeStore(state(), upload: { _, _ in
            try await suspendUntilCancelled()
            throw CancellationError()
        })

        await store.send(.enqueue([pending(TestFile.aText, 0), pending(TestFile.bText, 1)])) {
            $0.jobs = [job(TestFile.aText, 0, .queued), job(TestFile.bText, 1, .queued)]
        }
        await store.receive(\.startNextIfIdle) { markUploading(&$0, 0) }
        await store.send(.cancelJobButtonTapped(id: UUID(0))) { $0.jobs[id: UUID(0)] = nil }
        await store.receive(\.startNextIfIdle) { markUploading(&$0, 1) }
        await store.send(.cancelAllButtonTapped) { $0.jobs = [] }
        await store.receive(\.delegate.queueEmptied)
        await store.finish()
        #expect(Set(discarded.value) == [fileURL(TestFile.aText), fileURL(TestFile.bText)])
    }

    @Test("Cancel all asks first: keeping on leaves the queue alone, confirming empties it")
    func cancelAllAsksFirst() async {
        let store = makeStore(state([job(TestFile.aText, 0, .failed(TestAccount.rejectedPassword))]))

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
    func cancellingTheOnlyJob() async {
        let store = makeStore(state(
            [job(TestFile.aText, 0, .failed(TestAccount.rejectedPassword))]
        ))

        await store.send(.cancelJobButtonTapped(id: UUID(0))) {
            $0.jobs = []
        }
        await store.receive(\.startNextIfIdle)
        await store.receive(\.delegate.queueEmptied)
        await store.finish()
        #expect(discarded.value == [fileURL(TestFile.aText)])
    }

    @Test
    func cancellingTheLastPendingJobAfterSomeFinishedStillReportsTheFinishedFiles() async {
        let store = makeStore(state([job(TestFile.aText, 0, .completed), job(TestFile.bText, 1, .running)]))

        await store.send(.cancelJobButtonTapped(id: UUID(1))) { $0.jobs[id: UUID(1)] = nil }
        await store.receive(\.startNextIfIdle)
        await store.receive(.delegate(.queueFinished(
            summary(uploaded: 1, failed: 0, lastDestination: TestFolder.inbox, changedPaths: [TestFolder.inbox])
        )))
        await store.finish()
        #expect(discarded.value == [fileURL(TestFile.bText)])
    }

    @Test
    func cancellingAJobWhileOthersStillRunDoesNotAnnounceTheQueueFinished() async {
        let store = makeStore(
            state([
                job(TestFile.aText, 0, .completed),
                job(TestFile.bText, 1, .running),
                job(TestFile.cText, 2, .queued),
            ]),
            upload: { _, _ in
                try await suspendUntilCancelled()
                throw CancellationError()
            }
        )

        await store.send(.cancelJobButtonTapped(id: UUID(1))) { $0.jobs[id: UUID(1)] = nil }
        await store.receive(\.startNextIfIdle) { markUploading(&$0, 2) }
        await store.send(.cancelAllButtonTapped) { $0.jobs = [] }
        await store.receive(.delegate(.queueFinished(
            summary(uploaded: 1, failed: 0, lastDestination: TestFolder.inbox, changedPaths: [TestFolder.inbox])
        )))
        await store.receive(\.delegate.queueEmptied)
        await store.finish()
    }

    @Test
    func cancelAllWithFinishedFilesReportsThemToTheParent() async {
        let store = makeStore(state([
            job(TestFile.aText, 0, .completed), job(TestFile.bText, 1, .running), job(TestFile.cText, 2, .queued),
        ]))

        await store.send(.cancelAllButtonTapped) {
            $0.jobs = []
        }
        await store.receive(.delegate(.queueFinished(
            summary(uploaded: 1, failed: 0, lastDestination: TestFolder.inbox, changedPaths: [TestFolder.inbox])
        )))
        await store.receive(\.delegate.queueEmptied)
        await store.finish()
        #expect(Set(discarded.value) == [fileURL(TestFile.aText), fileURL(TestFile.bText), fileURL(TestFile.cText)])
    }

    @Test
    func cancelAllWithNothingFinishedStaysQuiet() async {
        let store = makeStore(state([job(TestFile.dText, 0, .running)]))

        await store.send(.cancelAllButtonTapped) { $0.jobs = [] }

        await store.receive(\.delegate.queueEmptied)
        await store.finish()
        #expect(discarded.value == [fileURL(TestFile.dText)])
    }

    @Test
    func cancelAllOnAQueueThatAlreadyAnnouncedItselfDoesNotAnnounceItAgain() async {
        let store = makeStore(state([job(TestFile.aText, 0, .completed)]))

        await store.send(.cancelAllButtonTapped) { $0.jobs = [] }

        await store.receive(\.delegate.queueEmptied)
        await store.finish()
    }

    @Test
    func clearRemovesFinishedJobsDiscardsTheirFiles() async {
        let store = makeStore(state(
            [job(TestFile.aText, 0, .completed), job(TestFile.bText, 1, .failed(TestAccount.rejectedPassword))]
        ))

        await store.send(.clearFinishedButtonTapped) {
            $0.jobs = []
        }
        await store.receive(\.delegate.queueEmptied)
        await store.finish()
        #expect(Set(discarded.value) == [fileURL(TestFile.aText), fileURL(TestFile.bText)])
    }

    @Test
    func clearCompletedKeepsFailedJobsAndTheirFiles() async {
        let failed = job(TestFile.bText, 1, .failed(TestAccount.rejectedPassword))
        let store = makeStore(state([job(TestFile.aText, 0, .completed), failed]))

        await store.send(.clearCompletedButtonTapped) { $0.jobs = [failed] }
        await store.finish()
        #expect(discarded.value == [fileURL(TestFile.aText)])
    }

    @Test
    func clearKeepsJobsThatAreStillRunning() async {
        let running = job(TestFile.bText, 1, .running)
        let store = makeStore(state([job(TestFile.aText, 0, .completed), running]))

        await store.send(.clearFinishedButtonTapped) { $0.jobs = [running] }
        await store.finish()
        #expect(discarded.value == [fileURL(TestFile.aText)])
    }
}
