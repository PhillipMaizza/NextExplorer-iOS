import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import FilesSupportTestSupport
@testable import FilesTransfers
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct UploadsQueueTests: UploadsTestSupport {
    typealias Job = UploadsFeature.UploadJob

    let uploadCalls = LockIsolated<[UploadCall]>([])
    let discarded = LockIsolated<[URL]>([])
    let sweeps = LockIsolated(0)

    @Test
    func filesUploadOneAtATimeAndTheQueueFinishes() async {
        let store = makeStore(state())

        await store.send(.enqueue([pending(TestFile.aText, 0), pending(TestFile.bText, 1)])) {
            $0.jobs = [job(TestFile.aText, 0, .queued), job(TestFile.bText, 1, .queued)]
        }
        await store.receive(\.startNextIfIdle) { markUploading(&$0, 0) }
        #expect(store.state.jobs[id: UUID(1)]?.status == .queued)

        await store.receive(\.uploadResponse) { markCompleted(&$0, 0) }
        await store.receive(\.startNextIfIdle) { markUploading(&$0, 1) }
        await store.receive(\.uploadResponse) { markCompleted(&$0, 1) }
        await store.receive(.delegate(.queueFinished(
            summary(uploaded: 2, failed: 0, lastDestination: TestFolder.inbox, changedPaths: [TestFolder.inbox])
        )))
        await store.finish()

        #expect(!store.state.isActive)
        #expect(uploadCalls.value == [
            UploadCall(fileURL: fileURL(TestFile.aText), fileName: TestFile.aText, destination: TestFolder.inbox),
            UploadCall(fileURL: fileURL(TestFile.bText), fileName: TestFile.bText, destination: TestFolder.inbox),
        ])
        #expect(Set(discarded.value) == [fileURL(TestFile.aText), fileURL(TestFile.bText)])
    }

    @Test
    func aNewRunDiscardsStagedCopiesOfDroppedFailuresAndLeavesKeptShares() async {
        let staged = FileManager.default.temporaryDirectory.appendingPathComponent(TestFile.aText)
        let failed = Job(
            upload: PendingUpload(
                id: UUID(0),
                fileURL: staged,
                fileName: TestFile.aText,
                destination: TestFolder.inbox
            ),
            progress: 0,
            status: .failed(TestFile.aText),
            startedAt: nil,
            autoRetryCount: 0
        )
        let store = makeStore(state([failed, job(TestFile.bText, 1, .failed(TestFile.bText))]))

        await store.send(.enqueue([pending(TestFile.cText, 2)])) {
            $0.jobs = [job(TestFile.cText, 2, .queued)]
        }
        await store.receive(\.startNextIfIdle) { markUploading(&$0, 2) }
        await store.receive(\.uploadResponse) { markCompleted(&$0, 2) }
        await store.receive(\.delegate.queueFinished)
        await store.finish()

        #expect(Set(discarded.value) == [staged, fileURL(TestFile.cText)])
    }

    @Test
    func enqueueingNothingDoesNothing() async {
        let store = makeStore(state())

        await store.send(.enqueue([]))
        #expect(uploadCalls.value.isEmpty)
    }

    @Test
    func aFileAlreadyInTheQueueIsNotQueuedAgain() async {
        let store = makeStore(state([job(TestFile.aText, 0, .failed("nope"))]))

        await store.send(.enqueue([pending(TestFile.aText, 0)]))

        #expect(uploadCalls.value.isEmpty, "the Share Extension's kept files are offered at every foreground")
    }

    @Test
    func aFreshBatchDropsTheFinishedRowsOfThePreviousOne() async {
        let store = makeStore(state([
            job(TestFile.oldText, 0, .completed),
            job("bad.txt", 1, .failed(TestAccount.rejectedPassword)),
        ]))

        await store.send(.enqueue([pending(TestFile.newText, 2)])) {
            $0.jobs = [job(TestFile.newText, 2, .queued)]
        }
        await store.receive(\.startNextIfIdle) { markUploading(&$0, 2) }
        await store.receive(\.uploadResponse) { markCompleted(&$0, 2) }
        await store.receive(\.delegate)
        await store.finish()
    }

    @Test
    func enqueueingWhileBusyKeepsTheRunningJobAndAppendsTheNewOnes() async {
        let store = makeStore(state([job(TestFile.aText, 0, .running, startedAt: MockDate.date)]), upload: { _, _ in
            try await suspendUntilCancelled()
            throw CancellationError()
        })

        await store.send(.enqueue([pending(TestFile.bText, 1)])) {
            $0.jobs.append(job(TestFile.bText, 1, .queued))
        }
        await store.receive(\.startNextIfIdle)
        #expect(uploadCalls.value.isEmpty)

        await store.send(.cancelAllButtonTapped) { $0.jobs = [] }

        await store.receive(\.delegate.queueEmptied)
        await store.finish()
    }

    @Test("The staged copy is gone before the queue hears the file landed, so a crash cannot send it twice")
    func aLandedFileIsDiscardedBeforeItsAnswer() async {
        let store = makeStore(state([job(TestFile.aText, 0, .queued)]))

        await store.send(.startNextIfIdle) { markUploading(&$0, 0) }
        await store.receive(\.uploadResponse) {
            #expect(discarded.value == [fileURL(TestFile.aText)])
            markCompleted(&$0, 0)
        }
        await store.receive(\.delegate.queueFinished)
    }

    @Test("Files still waiting are counted for the next launch until they are done or cancelled")
    func waitingUploadsAreRemembered() async {
        @Shared(.unfinishedUploads) var unfinished
        let waiting = [0, 1].map { id in
            PendingUpload(
                id: UUID(id),
                fileURL: FileManager.default.temporaryDirectory.appendingPathComponent("\(id)"),
                fileName: TestFile.aText,
                destination: TestFolder.inbox
            )
        }
        let store = makeStore(state(), upload: { _, _ in try await suspendUntilCancelled() })

        await store.send(.enqueue(waiting)) {
            $0.jobs = IdentifiedArray(uniqueElements: waiting.map { Job(upload: $0, progress: 0, status: .queued) })
        }
        #expect(unfinished == 2)
        await store.receive(\.startNextIfIdle) { markUploading(&$0, 0) }
        await store.send(.cancelAllButtonTapped) { $0.jobs = [] }
        await store.receive(\.delegate.queueEmptied)
        #expect(unfinished == 0)
    }

    @Test("A file landing in a new folder takes the folder's creation off the undo list")
    func aLandedUploadForgetsTheCreationOfItsFolder() async {
        @Shared(.inMemory(FileUndoEntry.sharedKey)) var undoStack: [FileUndoEntry] = []
        let folder = BrowseFixtures.folder(TestFolder.inbox)
        $undoStack.withLock { $0 = [FileUndoEntry(.madeNew(folder))] }
        let store = makeStore(state([job(TestFile.aText, 0, .running)]))

        await store.send(.uploadResponse(id: UUID(0), .success(true))) { markCompleted(&$0, 0) }
        await store.receive(\.delegate.queueFinished)

        #expect(undoStack.isEmpty)
    }

    @Test
    func progressEstimatesTheTimeLeftFromTheRateSoFar() async {
        let startedAt = now.addingTimeInterval(-4)
        let store = makeStore(state([
            job(TestFile.aText, 0, .running, startedAt: startedAt),
            job(TestFile.bText, 1, .queued),
        ]))

        await store.send(.progress(id: UUID(0), 0.5)) {
            $0.jobs[id: UUID(0)]?.progress = 0.5
            $0.jobs[id: UUID(0)]?.fractionPerSecond = 0.125
            $0.jobs[id: UUID(0)]?.lastProgressAt = now
        }
        #expect(store.state.estimatedSecondsRemaining == 12)
    }

    @Test
    func progressIsThrottledToTwoPercentStepsAndAlwaysReportsCompletion() async {
        let store = makeStore(state([job(TestFile.aText, 0, .queued)]), upload: { _, progress in
            progress(0.01)
            progress(0.5)
            progress(0.51)
            progress(1)
        })

        await store.send(.startNextIfIdle) { markUploading(&$0, 0) }
        await store.receive(.progress(id: UUID(0), 0.5)) { $0.jobs[id: UUID(0)]?.progress = 0.5 }
        await store.receive(.progress(id: UUID(0), 1)) { $0.jobs[id: UUID(0)]?.progress = 1 }
        await store.receive(\.uploadResponse) { markCompleted(&$0, 0) }
        await store.receive(\.delegate)
        await store.finish()
    }

    @Test
    func aResponseForAJobThatIsGoneIsIgnored() async {
        let store = makeStore(state([job(TestFile.aText, 0, .completed)]))

        await store.send(.uploadResponse(id: UUID(7), .success(true)))
        #expect(discarded.value.isEmpty)
    }

    @Test
    func batchFinishedReportsEveryDistinctDestinationThatSucceeded() async {
        let store = makeStore(state())

        await store.send(.enqueue([
            pending(TestFile.aText, 0, destination: TestFolder.inbox),
            pending(TestFile.bText, 1, destination: TestFolder.inbox),
            pending(TestFile.cText, 2, destination: TestFolder.archive),
        ])) {
            $0.jobs = [
                job(TestFile.aText, 0, .queued, destination: TestFolder.inbox),
                job(TestFile.bText, 1, .queued, destination: TestFolder.inbox),
                job(TestFile.cText, 2, .queued, destination: TestFolder.archive),
            ]
        }
        await store.receive(\.startNextIfIdle) { markUploading(&$0, 0) }
        await store.receive(\.uploadResponse) { markCompleted(&$0, 0) }
        await store.receive(\.startNextIfIdle) { markUploading(&$0, 1) }
        await store.receive(\.uploadResponse) { markCompleted(&$0, 1) }
        await store.receive(\.startNextIfIdle) { markUploading(&$0, 2) }
        await store.receive(\.uploadResponse) { markCompleted(&$0, 2) }
        await store.receive(.delegate(.queueFinished(
            summary(
                uploaded: 3,
                failed: 0,
                lastDestination: TestFolder.archive,
                changedPaths: [TestFolder.inbox, TestFolder.archive]
            )
        )))
        await store.finish()
    }

    @Test
    func overallProgressCountsFinishedFilesAndTheOneInFlight() {
        var queue = state()
        #expect(queue.overallProgress == nil)

        var inFlight = job(TestFile.bText, 1, .running)
        inFlight.progress = 0.5
        queue.jobs = [
            job(TestFile.aText, 0, .completed),
            inFlight,
            job(TestFile.cText, 2, .queued),
            job(TestFile.dText, 3, .queued),
        ]

        #expect(queue.overallProgress == 0.375)
        #expect(queue.remainingCount == 3)
        #expect(queue.completedCount == 1)
        #expect(queue.currentJob?.upload.fileName == TestFile.bText)
        #expect(queue.hasClearableJobs)
    }

    struct BarCase: Sendable {
        let statuses: [TransferJobStatus]
        let isActive: Bool
        let isBarVisible: Bool
    }

    @Test(
        "The bar stays up while uploads run and while failures wait",
        arguments: [
            BarCase(statuses: [], isActive: false, isBarVisible: false),
            BarCase(statuses: [.queued], isActive: true, isBarVisible: true),
            BarCase(statuses: [.running, .completed], isActive: true, isBarVisible: true),
            BarCase(statuses: [.completed], isActive: false, isBarVisible: false),
            BarCase(statuses: [.completed, .failed("x")], isActive: false, isBarVisible: true),
        ]
    )
    func barVisibility(_ testCase: BarCase) {
        let queue = state(testCase.statuses.enumerated().map { job("f\($0.offset)", $0.offset, $0.element) })

        #expect(queue.isActive == testCase.isActive)
        #expect(queue.isBarVisible == testCase.isBarVisible)
    }

    @Test
    func queueTotalCountsFinishedFilesAndTheOneInFlight() {
        let locale = Locale(identifier: "en_US")
        let done = job(TestFile.aText, 0, .completed, size: 1_000_000)
        var inFlight = job(TestFile.bText, 1, .running, size: 1_000_000)
        inFlight.progress = 0.5

        #expect(state([done]).queueTotal(locale: locale) == TransferQueueTotal(
            text: L10n.DownloadQueue.bytesOf("1.0", DownloadProgressText.bytes(1_000_000, locale: locale)),
            fraction: 1
        ))
        #expect(state([done, inFlight]).queueTotal(locale: locale) == TransferQueueTotal(
            text: L10n.DownloadQueue.bytesOf("1.5", DownloadProgressText.bytes(2_000_000, locale: locale)),
            fraction: 0.75
        ))
        #expect(state([job(TestFile.cText, 2, .queued)]).queueTotal(locale: locale) == nil)
    }
}
