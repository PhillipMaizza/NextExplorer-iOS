import CoreModels
import FilesSupport
@testable import FilesTransfers
import Testing
import TestUtils

@MainActor
struct DownloadJobTransferStatusTests {
    @Test(arguments: [
        (TransferJobStatus.queued, TransferQueueRow.Status.waiting),
        (.running, .running(progress: nil, detail: TestFile.bText)),
        (.completed, .done(SampleName.notesText)),
        (.failed(TestFailure.serverDown), .failed(TestFailure.serverDown)),
    ])
    func downloadJobMapsToTransferStatus(
        status: TransferJobStatus,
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
}
