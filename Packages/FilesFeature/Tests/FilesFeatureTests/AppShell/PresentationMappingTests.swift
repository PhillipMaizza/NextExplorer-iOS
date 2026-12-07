import CoreModels
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

@MainActor
struct PresentationMappingTests {
    @Test(arguments: [
        (
            OfflineDownloadProgress.Phase.failed(TestFailure.offline),
            TransferQueueRow.Status.failed(TestFailure.offline)
        ),
        (.downloading, .running(progress: 0.5, detail: TestFile.aText)),
        (.preparing, .running(progress: nil, detail: nil)),
        (.idle, .waiting),
        (.completed, .waiting),
        (.waitingForNetwork, .waiting),

    ])
    func offlinePhaseMapsToTransferStatus(
        phase: OfflineDownloadProgress.Phase,
        expected: TransferQueueRow.Status
    ) {
        var progress = OfflineDownloadProgress()
        progress.phase = phase
        progress.filesTotal = 2
        progress.unitsDone = 1
        #expect(progress.transferStatus(timeLeft: TestFile.aText) == expected)
    }

    @Test(arguments: [
        (OfflineDownloadProgress.Phase.downloading, true),
        (.preparing, false),
        (.idle, false),
        (.failed(TestFailure.offline), false),
    ])
    func offlineBarProgressExistsOnlyWhileDownloading(phase: OfflineDownloadProgress.Phase, hasProgress: Bool) {
        var progress = OfflineDownloadProgress()
        progress.phase = phase
        #expect((progress.barProgress != nil) == hasProgress)
    }

    @Test(arguments: [
        (DownloadQueueFeature.DownloadJob.Status.queued, TransferQueueRow.Status.waiting),
        (.downloading, .running(progress: nil, detail: TestFile.bText)),
        (.completed, .done(SampleName.notesText)),
        (.failed(TestFailure.serverDown), .failed(TestFailure.serverDown)),
    ])
    func downloadJobMapsToTransferStatus(
        status: DownloadQueueFeature.DownloadJob.Status,
        expected: TransferQueueRow.Status
    ) {
        let item = FileItem(
            name: TestFile.aText,
            path: TestFolder.docs,
            dateModified: MockDate.date,
            size: 1,
            kind: TestKind.text
        )
        let job = DownloadQueueFeature.DownloadJob(id: TestID.uuid(), item: item, status: status)
        #expect(job.transferStatus(detail: TestFile.bText, savedLabel: SampleName.notesText) == expected)
    }

    @Test(arguments: [
        (ListPhase.empty, false),
        (.content, true),
        (.loading, true),
        (.error, true),
        (.noResults, true),
    ])
    func listPhaseShowsFootnoteExceptWhenEmpty(phase: ListPhase, expected: Bool) {
        #expect(phase.showsFootnote == expected)
        #expect(phase.showsSearchField == expected)
    }

    @Test(arguments: [
        (TransferQueueRow.Status.waiting, [TransferRowAction.cancel]),
        (.running(progress: nil, detail: nil), [.cancel]),
        (.done(TestFile.aText), [.clear]),
        (.failed(TestFailure.offline), [.retry, .clear]),
    ])
    func statusOffersItsActions(status: TransferQueueRow.Status, actions: [TransferRowAction]) {
        #expect(status.macActions == actions)
    }
}
