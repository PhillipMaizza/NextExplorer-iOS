import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import Testing

@Suite(.isolatedDependencies)
@MainActor
struct OfflineSettingsFeatureTests {
    private func state(size: Int64 = 0) -> OfflineSettingsFeature.State {
        OfflineSettingsFeature.State(
            serverURL: SettingsTestSupport.serverURL,
            offlineSize: size,
            removeOfflinePhase: .idle
        )
    }

    @Test
    func removingAsksFirstThenZeroesTheSizeAndTellsTheEngine() async {
        let store = TestStore(initialState: state(size: 9)) {
            OfflineSettingsFeature()
        }

        await store.send(.removeOfflineTapped) {
            $0.removeOfflinePhase = .confirming
        }
        await store.send(.removeOfflineCancelled) {
            $0.removeOfflinePhase = .idle
        }
        await store.send(.removeOfflineConfirmed) {
            $0.offlineSize = 0
        }
        await store.receive(\.delegate, .removeOfflineFiles)
    }

    @Test
    func refreshReadsTheStoreSize() async {
        let store = TestStore(initialState: state()) {
            OfflineSettingsFeature()
        } withDependencies: {
            $0.offlineFileStore = .inMemory(copyMetadata: [:])
            $0.offlineFileStore.totalSizeBytes = { 42 }
        }

        await store.send(.refreshOfflineSize)
        await store.receive(\.offlineSizeResponse) {
            $0.offlineSize = 42
        }
    }

    @Test
    func theButtonsHandTheirIntentToTheEngine() async {
        let store = TestStore(initialState: state()) {
            OfflineSettingsFeature()
        }

        await store.send(.cancelOfflineDownloadTapped)
        await store.receive(\.delegate, .cancelOfflineDownload)
        await store.send(.openDownloadQueueTapped)
        await store.receive(\.delegate, .openDownloadQueue)
        await store.send(.resyncOfflineTapped)
        await store.receive(\.delegate, .resyncOffline)
    }

    @Test
    func cancellingThePickerClosesItWithoutStartingADownload() async {
        let store = TestStore(initialState: state()) {
            OfflineSettingsFeature()
        }

        await store.send(.offlineDownloadButtonTapped) {
            $0.offlineSelection = OfflineSelectionFeature.State(serverURL: SettingsTestSupport.serverURL)
        }
        await store.send(.offlineSelection(.presented(.delegate(.cancelled)))) {
            $0.offlineSelection = nil
        }
    }
}
