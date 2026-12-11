import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct ServerInfoFeatureTests {
    private func makeStore() -> TestStoreOf<ServerInfoFeature> {
        let state = ServerInfoFeature.State(serverURL: SettingsTestSupport.serverURL, features: nil, serverUsage: [])
        state.$branding.withLock { $0 = Branding() }
        return TestStore(initialState: state) { ServerInfoFeature() }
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
}
