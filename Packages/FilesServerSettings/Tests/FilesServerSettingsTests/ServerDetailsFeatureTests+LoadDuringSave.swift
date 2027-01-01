import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
import Testing
import TestUtils

extension ServerDetailsFeatureTests {
    @Test
    func aLoadStillRunningWhenTheSaveStartsNeverReplacesTheSavedBranding() async {
        let saved = Branding(appName: TestFolder.rivendell, appLogoUrl: Branding.defaultLogoPath)
        let load = AsyncGate()
        let store = TestStore(initialState: makeState()) {
            ServerDetailsFeature()
        } withDependencies: {
            $0.filesClient.fetchBranding = { _ in
                try await load.wait()
                return Branding(appName: "Explorer", appLogoUrl: Branding.defaultLogoPath)
            }
            $0.filesClient.updateBranding = { _, _, _ in saved }
        }

        await store.send(.onAppear)
        await store.send(.nameChanged(TestFolder.rivendell)) { $0.nameDraft = TestFolder.rivendell }
        await store.send(.updateButtonTapped) { $0.isSaving = true }
        await store.receive(\.saveResponse.success) {
            $0.isSaving = false
            $0.branding = saved
            $0.$sharedBranding.withLock { $0 = saved }
        }
        load.open()
        await store.finish()
    }

    @Test
    func openingThePageDuringASaveDoesNotLoad() async {
        var state = makeState()
        state.isSaving = true
        let loads = LockIsolated(0)
        let store = TestStore(initialState: state) {
            ServerDetailsFeature()
        } withDependencies: {
            $0.filesClient.fetchBranding = { _ in
                loads.withValue { $0 += 1 }
                throw FilesClientError.offline
            }
        }

        await store.send(.onAppear)
        await store.finish()

        #expect(loads.value == 0)
    }
}
