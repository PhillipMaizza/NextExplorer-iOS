import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

extension DownloadQueueFeatureTests {
    private func state(_ statuses: [Job.Status]) -> DownloadQueueFeature.State {
        var state = DownloadQueueFeature.State(serverURL: serverURL)
        state.jobs = IdentifiedArray(uniqueElements: statuses.enumerated().map { index, status in
            Job(id: UUID(index), item: file("f\(index).txt"), status: status)
        })
        return state
    }

    @Test(
        "Clear and Clear Completed are offered only when a job is finished, and only completed ones count as saved",
        arguments: [
            ([Job.Status](), false, false),
            ([.queued, .downloading], false, false),
            ([.failed("x")], true, false),
            ([.completed], true, true),
            ([.queued, .failed("x"), .completed], true, true),
        ]
    )
    func finishedJobsDecideWhatCanBeCleared(statuses: [Job.Status], clearable: Bool, completed: Bool) {
        let state = state(statuses)

        #expect(state.hasClearableJobs == clearable)
        #expect(state.hasCompletedJobs == completed)
    }

    @Test("The bar names the one file in flight, and counts the rest once several are left")
    func theBarTitleNamesOneFileOrCountsMany() {
        #expect(state([.downloading]).barTitle == L10n.DownloadQueue.barTitleOne("f0.txt"))
        #expect(state([.downloading, .queued]).barTitle == L10n.DownloadQueue.barTitleMany(2))
        #expect(state([.queued]).barTitle == L10n.DownloadQueue.barTitleMany(1))
        #expect(state([.completed, .downloading]).barTitle == L10n.DownloadQueue.barTitleOne("f1.txt"))
    }

    @Test("Overall progress is the finished files plus the file in flight, over every file")
    func overallProgressCountsFinishedFilesAndTheFileInFlight() {
        #expect(state([]).overallProgress == nil)

        var half = state([.completed, .downloading, .queued, .queued])
        half.jobs[id: UUID(1)]?.receivedBytes = 50
        half.jobs[id: UUID(1)]?.expectedBytes = 100
        #expect(half.overallProgress == 0.375)
    }
}
