@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

struct UploadJobQueueStatusTests {
    private typealias JobStatus = UploadsFeature.UploadJob.Status

    @Test
    func queuedWaitsAndUploadingCarriesProgressAndTimeLeft() {
        #expect(JobStatus.queued.queueStatus(progress: 0, timeLeft: nil, destination: TestPath.root) == .waiting)
        #expect(
            JobStatus.uploading.queueStatus(progress: 0.5, timeLeft: TestFailure.offline, destination: TestPath.root)
                == .running(progress: 0.5, detail: TestFailure.offline)
        )
    }
}
