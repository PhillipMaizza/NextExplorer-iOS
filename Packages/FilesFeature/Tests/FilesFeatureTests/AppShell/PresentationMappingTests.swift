import CoreModels
@testable import FilesFeature
import FilesSettings
import FilesSupport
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
        (ListPhase.empty, false),
        (.content, true),
        (.loading, true),
        (.error, true),
        (.noResults, true),
    ])
    func listPhaseShowsFootnoteExceptWhenEmpty(phase: ListPhase, expected: Bool) {
        #expect(phase.showsChrome == expected)
    }
}
