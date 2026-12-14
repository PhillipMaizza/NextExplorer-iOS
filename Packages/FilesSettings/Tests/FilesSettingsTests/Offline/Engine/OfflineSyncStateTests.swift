import FilesClient
@testable import FilesSettings
import Localization
import Testing

/// A pinned row says what the run is doing with it: nothing extra when current, a short state otherwise.
struct OfflineSyncStateTests {
    @Test("Each run phase maps to one row state", arguments: [
        (OfflineDownloadProgress.Phase.idle, OfflineSyncState.upToDate),
        (.completed, .upToDate),
        (.preparing, .updating),
        (.downloading, .updating),
        (.waitingForNetwork, .waitingForNetwork),
        (.failed("Disk full"), .failed),
    ])
    func phaseMapsToState(phase: OfflineDownloadProgress.Phase, expected: OfflineSyncState) {
        #expect(OfflineSyncState(phase: phase) == expected)
    }
}
