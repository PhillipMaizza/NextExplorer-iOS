import AuthClient
@testable import AuthFeature
import ComposableArchitecture
import CoreModels
import Foundation
import Testing
import TestUtils

extension LoginFormSignInTests {
    @Test("Editing the host during the SSO success beat drops the hand off to the abandoned server")
    func editingTheHostDuringTheSSOHandOffDropsIt() async {
        let ssoUser = User(id: "sso-1", username: "ssouser", email: TestUser.ssoEmail, roles: ["user"])
        let clock = TestClock()
        let store = LoginFormTestSupport.makeStore(
            LoginFormFeature.State(
                currentPage: .credentials,
                connectionPhase: .success,
                host: LoginFormConstants.ssoHost,
                authStatus: AuthStatus(localEnabled: false, oidcEnabled: true)
            ),
            clock: clock
        ) {
            $0.authClient.loginOIDC = { _, _ in ssoUser }
        }
        await store.send(.ssoButtonTapped) { $0.oidcPhase = .authenticating }
        await store.receive(\.oidcResponse) { $0.oidcPhase = .success }
        await store.send(.binding(.set(\.host, LoginFormConstants.nasHost))) {
            $0.host = LoginFormConstants.nasHost
            $0.currentPage = .server
            $0.connectionPhase = .idle
            $0.oidcPhase = .idle
            $0.authStatus = nil
        }
        await store.receive(\.certificate.lookUpRequested)
        await clock.advance(by: .seconds(1))
    }
}
