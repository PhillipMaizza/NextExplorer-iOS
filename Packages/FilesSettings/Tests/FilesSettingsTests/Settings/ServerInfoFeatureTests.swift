import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesSettings
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct ServerInfoFeatureTests {
    private let media = Volume(name: "media", path: "media")
    private let home = Volume(name: "home", path: "home")

    private func makeState() -> ServerInfoFeature.State {
        let state = ServerInfoFeature.State(serverURL: SettingsTestSupport.serverURL, features: nil, serverUsage: [])
        state.$branding.withLock { $0 = Branding() }
        return state
    }

    private func makeStore(
        configure: @escaping (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<ServerInfoFeature> {
        TestStore(initialState: makeState()) {
            ServerInfoFeature()
        } withDependencies: {
            configure(&$0)
        }
    }

    @Test
    func appearingLoadsTheBrandingThenTheFeatures() async {
        let featuresGate = AsyncGate()
        let branding = Branding(appName: TestID.name())
        let features = ServerFeatures(isVolumeUsageEnabled: false)
        let store = makeStore {
            $0.filesClient.fetchBranding = { _ in branding }
            $0.filesClient.serverFeatures = { _ in
                try await featuresGate.wait()
                return features
            }
        }

        await store.send(.appeared)
        await store.receive(\.brandingResponse.success) {
            $0.$branding.withLock { $0 = branding }
        }
        featuresGate.open()
        await store.receive(\.serverFeaturesResponse) {
            $0.features = features
        }
    }

    @Test
    func appearingWithBothAnswersFailingChangesNothing() async {
        let brandingGate = AsyncGate()
        let store = makeStore {
            $0.filesClient.fetchBranding = { _ in
                try await brandingGate.wait()
                throw FilesClientError.offline
            }
            $0.filesClient.serverFeatures = { _ in throw FilesClientError.offline }
        }

        await store.send(.appeared)
        brandingGate.open()
        await store.receive(\.brandingResponse.failure)
    }

    @Test
    func loadedBrandingReachesEveryScreenSharingIt() async {
        let store = makeStore()
        let branding = Branding(appName: TestID.name())

        await store.send(.brandingResponse(.success(branding))) {
            $0.$branding.withLock { $0 = branding }
        }

        @Shared(.inMemory(Branding.sharedKey)) var shared = Branding()
        #expect(shared == branding)
    }

    @Test
    func aFailedBrandingLoadKeepsTheSharedOne() async {
        let store = makeStore()

        await store.send(.brandingResponse(.failure(.offline)))

        @Shared(.inMemory(Branding.sharedKey)) var shared = Branding()
        #expect(shared == Branding())
    }

    @Test
    func featuresWithoutVolumeUsageReadNoVolumes() async {
        let volumeReads = LockIsolated(0)
        let store = makeStore {
            $0.filesClient.volumes = { _ in
                volumeReads.withValue { $0 += 1 }
                return []
            }
        }

        await store.send(.serverFeaturesResponse(ServerFeatures(isVolumeUsageEnabled: false))) {
            $0.features = ServerFeatures(isVolumeUsageEnabled: false)
        }

        #expect(volumeReads.value == 0)
    }

    @Test
    func aFailedVolumeListLeavesTheUsageEmpty() async {
        let store = makeStore {
            $0.filesClient.volumes = { _ in throw FilesClientError.offline }
        }

        await store.send(.serverFeaturesResponse(ServerFeatures(isVolumeUsageEnabled: true))) {
            $0.features = ServerFeatures(isVolumeUsageEnabled: true)
        }
    }

    @Test
    func theVolumeListThenFillsInEachBar() async {
        let homeGate = AsyncGate()
        let mediaUsage = StorageUsage(path: "media", size: 40, free: 60, total: 100)
        let homeUsage = StorageUsage(path: "home", size: 0, free: 0, total: 0)
        let store = makeStore {
            $0.filesClient.volumes = { [media, home] _ in [media, home] }
            $0.filesClient.fetchUsage = { _, path in
                if path == "home" {
                    try await homeGate.wait()
                    return homeUsage
                }
                return mediaUsage
            }
        }

        await store.send(.serverFeaturesResponse(ServerFeatures(isVolumeUsageEnabled: true))) {
            $0.features = ServerFeatures(isVolumeUsageEnabled: true)
        }
        await store.receive(\.volumesResponse) {
            $0.serverUsage = [
                SettingsFeature.VolumeUsage(volume: media, usage: nil),
                SettingsFeature.VolumeUsage(volume: home, usage: nil),
            ]
        }
        await store.receive(\.serverUsageResponse) { $0.serverUsage[id: "media"]?.usage = mediaUsage }
        homeGate.open()
        await store.receive(\.serverUsageResponse) { $0.serverUsage[id: "home"]?.usage = homeUsage }
    }

    @Test
    func aVolumeWhoseUsageFailsKeepsItsRowWithoutABar() async {
        let store = makeStore {
            $0.filesClient.volumes = { [media] _ in [media] }
            $0.filesClient.fetchUsage = { _, _ in throw FilesClientError.offline }
        }

        await store.send(.volumesResponse([media])) {
            $0.serverUsage = [SettingsFeature.VolumeUsage(volume: media, usage: nil)]
        }
        await store.receive(\.serverUsageResponse)
    }

    @Test
    func aUsageAnswerForAVolumeThatLeftTheListIsDropped() async {
        let homeGate = AsyncGate()
        let store = makeStore {
            $0.filesClient.fetchUsage = { _, path in
                if path == "home" {
                    try await homeGate.wait()
                }
                return StorageUsage(path: path, size: 1, free: 2, total: 3)
            }
        }

        await store.send(.volumesResponse([media, home])) {
            $0.serverUsage = [
                SettingsFeature.VolumeUsage(volume: media, usage: nil),
                SettingsFeature.VolumeUsage(volume: home, usage: nil),
            ]
        }
        await store.receive(\.serverUsageResponse) {
            $0.serverUsage[id: "media"]?.usage = StorageUsage(path: "media", size: 1, free: 2, total: 3)
        }
        await store.send(.volumesResponse([media])) {
            $0.serverUsage = [SettingsFeature.VolumeUsage(volume: media, usage: nil)]
        }
        await store.receive(\.serverUsageResponse) {
            $0.serverUsage[id: "media"]?.usage = StorageUsage(path: "media", size: 1, free: 2, total: 3)
        }
        homeGate.open()
        await store.receive(\.serverUsageResponse)
        #expect(store.state.serverUsage.ids == ["media"])
    }

    @Test
    func aVolumeListedTwiceShowsOneBar() async {
        let store = makeStore {
            $0.filesClient.fetchUsage = { _, _ in throw FilesClientError.offline }
        }

        await store.send(.volumesResponse([media, media])) {
            $0.serverUsage = [SettingsFeature.VolumeUsage(volume: media, usage: nil)]
        }
        await store.receive(\.serverUsageResponse)
        await store.receive(\.serverUsageResponse)
    }

    @Test
    func aNewerFeaturesAnswerRestartsTheVolumeRead() async {
        let gate = AsyncGate()
        let reads = LockIsolated(0)
        let store = makeStore {
            $0.filesClient.volumes = { [media] _ in
                reads.withValue { $0 += 1 }
                try await gate.wait()
                return [media]
            }
            $0.filesClient.fetchUsage = { _, _ in throw FilesClientError.offline }
        }
        let features = ServerFeatures(isVolumeUsageEnabled: true)

        await store.send(.serverFeaturesResponse(features)) { $0.features = features }
        await store.send(.serverFeaturesResponse(features))
        gate.open()
        await store.receive(\.volumesResponse) {
            $0.serverUsage = [SettingsFeature.VolumeUsage(volume: media, usage: nil)]
        }
        await store.receive(\.serverUsageResponse)
        #expect(reads.value == 2)
    }

    @Test(arguments: [
        (nil as ServerFeatures?, false, false),
        (ServerFeatures(isVolumeUsageEnabled: true), true, false),
        (ServerFeatures(officeExtensions: [TestKind.word]), false, true),
    ])
    func theFeaturesDecideWhatTheScreenOffers(features: ServerFeatures?, volumes: Bool, office: Bool) {
        var state = makeState()
        state.features = features

        #expect(state.isVolumeUsageEnabled == volumes)
        #expect(state.isOfficeEditorAvailable == office)
    }
}
