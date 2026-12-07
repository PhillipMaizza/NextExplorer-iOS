import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

extension UserManagementLoadingTests {
    @Test
    func aReloadAfterAPasswordChangeDoesNotCancelTheFeatureFlagLoad() async {
        let users = [makeUser(id: "1", admin: true)]
        let gate = AsyncGate()
        let store = makeStore(
            State(serverURL: serverURL, currentUserID: "me"),
            users: { users },
            features: {
                try await gate.wait()
                return ServerFeatures(isUserVolumesEnabled: true)
            }
        )

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.usersResponse.success) {
            $0.phase = .loaded
            $0.users = IdentifiedArray(uniqueElements: users)
        }
        await store.send(.passwordResponse(.success(true))) { $0.toast = L10n.UserManagement.toastPasswordUpdated }
        await store.receive(\.usersResponse.success)
        gate.open()
        await store.receive(\.featuresResponse) {
            $0.featuresPhase = .loaded
            $0.isUserVolumesEnabled = true
        }
    }
}
