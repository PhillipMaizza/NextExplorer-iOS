import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
@testable import FilesSettings
import FilesSettingsTestSupport
import Foundation
import NetworkClient
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SettingsAppearTests: SettingsFeatureTestSupport {
    // `onAppear` starts about ten effects at once, several of them synchronous reads (downloads,
    // caches, certificate) whose actions arrive in no fixed order, and ordering them would need the
    // process wide serial executor. So each answer it delivers is sent directly instead.

    @Test
    func theLoadedPreferencesReplaceTheSharedOnes() async {
        var state = makeState()
        state.filePreferences.preferencesPhase = .loading
        let store = makeStore(state: state)

        await store.send(.preferences(.preferencesResponse(.success(UserPreferences(
            shouldShowHiddenFiles: true,
            shouldShowThumbnails: false
        ))))) {
            $0.filePreferences.preferencesPhase = .loaded
            $0.$preferences.withLock { $0 = UserPreferences(shouldShowHiddenFiles: true, shouldShowThumbnails: false) }
        }
    }

    @Test
    func aFailedPreferencesLoadKeepsTheSharedOnes() async {
        var state = makeState()
        state.filePreferences.preferencesPhase = .loading
        let store = makeStore(state: state)

        await store.send(.preferences(.preferencesResponse(.failure(.sessionExpired)))) {
            $0.filePreferences.preferencesPhase = .failed(FilesClientError.sessionExpired.userMessage)
        }

        #expect(store.state.preferences == UserPreferences())
    }

    @Test
    func serverUsageStaysHiddenWhenTheFeatureIsOff() async {
        let volumeReads = LockIsolated(0)
        let store = TestStore(initialState: makeState()) {
            SettingsFeature()
        } withDependencies: {
            $0.filesClient.volumes = { _ in
                volumeReads.withValue { $0 += 1 }
                return []
            }
        }

        await store.send(.serverInfo(.serverFeaturesResponse(ServerFeatures(isVolumeUsageEnabled: false)))) {
            $0.serverInfo.features = ServerFeatures(isVolumeUsageEnabled: false)
        }

        #expect(!store.state.serverInfo.isVolumeUsageEnabled)
        #expect(store.state.serverInfo.serverUsage.isEmpty)
        #expect(volumeReads.value == 0)
    }

    @Test(
        "The ONLYOFFICE switch shows only when the server offers office types",
        arguments: [
            (officeExtensions: [TestKind.word], isAvailable: true),
            (officeExtensions: [String](), isAvailable: false),
        ]
    )
    func officeSwitchFollowsTheServer(officeExtensions: [String], isAvailable: Bool) async {
        let store = makeStore()
        #expect(!store.state.serverInfo.isOfficeEditorAvailable)

        await store.send(.serverInfo(.serverFeaturesResponse(ServerFeatures(officeExtensions: officeExtensions)))) {
            $0.serverInfo.features = ServerFeatures(officeExtensions: officeExtensions)
        }

        #expect(store.state.serverInfo.isOfficeEditorAvailable == isAvailable)
    }

    @Test
    func serverUsageLoadsAVolumeListThenFillsInEachBar() async {
        let homeGate = AsyncGate()
        let media = Volume(name: "media", path: "media")
        let home = Volume(name: "home", path: "home")
        let mediaUsage = StorageUsage(path: "media", size: 40, free: 60, total: 100)
        let homeUsage = StorageUsage(path: "home", size: 0, free: 0, total: 0)
        let store = TestStore(initialState: makeState()) {
            SettingsFeature()
        } withDependencies: {
            $0.filesClient.volumes = { _ in [media, home] }
            $0.filesClient.fetchUsage = { _, path in
                if path == "home" {
                    try await homeGate.wait()
                    return homeUsage
                }
                return mediaUsage
            }
        }

        await store
            .send(.serverInfo(.serverFeaturesResponse(ServerFeatures(isVolumeUsageEnabled: true)))) {
                $0.serverInfo.features = ServerFeatures(isVolumeUsageEnabled: true)
            }
        await store.receive(\.serverInfo.volumesResponse) {
            $0.serverInfo.serverUsage = [
                SettingsFeature.VolumeUsage(volume: media, usage: nil),
                SettingsFeature.VolumeUsage(volume: home, usage: nil),
            ]
        }
        await store
            .receive(\.serverInfo.serverUsageResponse) { $0.serverInfo.serverUsage[id: "media"]?.usage = mediaUsage }
        homeGate.open()
        await store
            .receive(\.serverInfo.serverUsageResponse) { $0.serverInfo.serverUsage[id: "home"]?.usage = homeUsage }

        // `home` came back all zeros: still stored, the view decides not to draw a bar.
        #expect(store.state.serverInfo.serverUsage[id: "home"]?.usage?.isMeaningful == false)
        #expect(store.state.serverInfo.serverUsage[id: "media"]?.usage?.used == 40)
    }

    @Test
    func aVolumeWhoseUsageFailsKeepsItsRowWithoutABar() async {
        let media = Volume(name: "media", path: "media")
        let store = TestStore(initialState: makeState()) {
            SettingsFeature()
        } withDependencies: {
            $0.filesClient.volumes = { _ in [media] }
            $0.filesClient.fetchUsage = { _, _ in throw FilesClientError.offline }
        }

        await store
            .send(.serverInfo(.serverFeaturesResponse(ServerFeatures(isVolumeUsageEnabled: true)))) {
                $0.serverInfo.features = ServerFeatures(isVolumeUsageEnabled: true)
            }
        await store.receive(\.serverInfo.volumesResponse) { $0.serverInfo.serverUsage = [SettingsFeature.VolumeUsage(
            volume: media,
            usage: nil
        )] }
        await store.receive(\.serverInfo.serverUsageResponse)
    }
}
