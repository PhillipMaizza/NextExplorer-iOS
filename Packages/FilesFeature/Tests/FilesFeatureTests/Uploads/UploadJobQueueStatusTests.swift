@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

struct UploadJobQueueStatusTests {
    private typealias JobStatus = UploadsFeature.UploadJob.Status

    @Test(arguments: [TestPath.root, TestPath.filesDocuments, TestPath.docsNote])
    func destinationLabelNamesTheLastFolderOrLocations(path: String) {
        let expected = path.isEmpty ? L10n.Browse.locations : (path as NSString).lastPathComponent
        #expect(JobStatus.destinationLabel(path) == expected)
    }

    @Test
    func queuedWaitsAndUploadingCarriesProgressAndTimeLeft() {
        #expect(JobStatus.queued.queueStatus(progress: 0, timeLeft: nil, destination: TestPath.root) == .waiting)
        #expect(
            JobStatus.uploading.queueStatus(progress: 0.5, timeLeft: TestFailure.offline, destination: TestPath.root)
                == .running(progress: 0.5, detail: TestFailure.offline)
        )
    }

    @Test
    func completedNamesTheDestinationAndFailedKeepsTheMessage() {
        #expect(
            JobStatus.completed.queueStatus(progress: 1, timeLeft: nil, destination: TestPath.filesDocuments)
                == .done(JobStatus.destinationLabel(TestPath.filesDocuments))
        )
        #expect(
            JobStatus.failed(TestFailure.serverDown).queueStatus(progress: 0, timeLeft: nil, destination: TestPath.root)
                == .failed(TestFailure.serverDown)
        )
    }
}
