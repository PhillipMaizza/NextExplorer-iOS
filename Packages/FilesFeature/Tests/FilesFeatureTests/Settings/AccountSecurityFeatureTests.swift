import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct AccountSecurityFeatureTests {
    private func state(
        password: SettingsFeature.PasswordStatus = .unknown,
        signIn: SettingsFeature.LocalSignInStatus = .unknown
    ) -> AccountSecurityFeature.State {
        AccountSecurityFeature.State(
            serverURL: SettingsTestSupport.serverURL,
            accountID: "account",
            passwordStatus: password,
            localSignInStatus: signIn,
            clientCertificateStatus: .empty
        )
    }

    @Test
    func aSettledStatusIsNotAskedForAgain() async {
        let store = TestStore(initialState: state(password: .present, signIn: .enabled)) {
            AccountSecurityFeature()
        }

        await store.send(.signInStatusRequested)
    }

    @Test
    func anUnsettledStatusIsAskedForAndFilledIn() async {
        let statusGate = AsyncGate()
        let store = TestStore(initialState: state()) {
            AccountSecurityFeature()
        } withDependencies: {
            $0.filesClient.fetchAuthMethods = { _ in [] }
            $0.filesClient.fetchAuthStatus = { _ in
                try await statusGate.wait()
                return AuthStatus(localEnabled: false, oidcEnabled: true)
            }
        }

        await store.send(.signInStatusRequested)
        await store.receive(\.authMethodsResponse) { $0.passwordStatus = .absent }
        statusGate.open()
        await store.receive(\.authStatusResponse) { $0.localSignInStatus = .disabled }
    }

    @Test
    func leavingTheTokensPaneClosesTheTokensScreen() async {
        var initial = state()
        initial.apiTokens = APITokensFeature.State(serverURL: SettingsTestSupport.serverURL, isPasswordRequired: false)
        let store = TestStore(initialState: initial) {
            AccountSecurityFeature()
        }

        await store.send(.apiTokensLeft) {
            $0.apiTokens = nil
        }
    }
}
