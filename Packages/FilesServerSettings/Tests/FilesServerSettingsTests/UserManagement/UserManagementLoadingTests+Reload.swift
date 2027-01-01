import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
@testable import FilesServerSettings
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
        await store.send(.passwordResponse(.success(true))) { $0.toast = DSToastNotice(
            L10n.UserManagement.toastPasswordUpdated,
            serial: 1
        ) }
        await store.receive(\.usersResponse.success)
        gate.open()
        await store.receive(\.featuresResponse) {
            $0.isUserVolumesEnabled = true
        }
    }
}
