import ComposableArchitecture
import CoreModels
import FilesSupport
@testable import FilesTransfers
import Foundation
import Localization
import Testing
import TestUtils

extension UploadsQueueTests {
    @Test(
        "Clear and Clear Completed are offered only when a job is finished, and only completed ones count",
        arguments: [
            ([TransferJobStatus](), false, false),
            ([.queued, .running], false, false),
            ([.failed("x")], true, false),
            ([.interrupted("x")], true, false),
            ([.queued, .failed("x"), .completed], true, true),
        ]
    )
    func finishedJobsDecideWhatCanBeCleared(statuses: [TransferJobStatus], clearable: Bool, completed: Bool) {
        let state = state(statuses.enumerated().map { job("f\($0.offset).txt", $0.offset, $0.element) })

        #expect(state.hasClearableJobs == clearable)
        #expect(state.hasCompletedJobs == completed)
    }

    @Test("A late progress report from a stopped run changes neither a queued nor a finished job")
    func lateProgressIsIgnoredOutsideARunningJob() async {
        let store = makeStore(state([job(TestFile.aText, 0, .queued), job(TestFile.bText, 1, .completed)]))

        await store.send(.progress(id: UUID(0), 0.4))
        await store.send(.progress(id: UUID(1), 0.2))
    }

    @Test("The bar names the one file in flight, and counts the rest once several are left")
    func theBarTitleNamesOneFileOrCountsMany() {
        #expect(state([job(TestFile.aText, 0, .running)]).barTitle == L10n.Uploads.barTitleOne(TestFile.aText))
        #expect(state([job(TestFile.aText, 0, .running), job(TestFile.bText, 1, .queued)]).barTitle == L10n.Uploads
            .barTitleMany(2))
        #expect(state([job(TestFile.aText, 0, .queued)]).barTitle == L10n.Uploads.barTitleMany(1))
        #expect(state([job(TestFile.aText, 0, .completed), job(TestFile.bText, 1, .running)]).barTitle
            == L10n.Uploads.barTitleOne(TestFile.bText))
    }

    @Test("Overall progress is the finished files plus the file in flight, over every file")
    func overallProgressCountsFinishedFilesAndTheFileInFlight() {
        #expect(state([]).overallProgress == nil)

        var flying = job(TestFile.bText, 1, .running)
        flying.progress = 0.5
        let half = state([
            job(TestFile.aText, 0, .completed),
            flying,
            job(TestFile.cText, 2, .queued),
            job(TestFile.dText, 3, .queued),
        ])
        #expect(half.overallProgress == 0.375)
    }
}
