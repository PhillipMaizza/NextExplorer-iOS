@testable import AuthFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import Foundation
import Localization
import Testing
import TestUtils

@MainActor
@Suite("Login form steps and password reveal", .isolatedDependencies)
struct LoginFormStepActionTests {
    private typealias Support = LoginFormTestSupport

    @Test("The reveal button flips the password between hidden and revealed")
    func togglingThePasswordRevealFlipsIt() async {
        let store = Support.makeStore(Support.credentialsState(), clock: TestClock())

        await store.send(.togglePasswordVisibility) { $0.passwordReveal = .revealed }
        await store.send(.togglePasswordVisibility) { $0.passwordReveal = .hidden }
    }

    @Test("Tapping the Server step from the credentials page goes back to the server page")
    func theServerStepGoesBackFromCredentials() async {
        let store = Support.makeStore(Support.credentialsState(), clock: TestClock())

        await store.send(.stepSelected(.server))
        await store.receive(\.backButtonTapped) {
            $0.currentPage = .server
            $0.authStatus = nil
        }
        await store.receive(\.certificate.lookUpRequested)
    }

    @Test("Tapping the Log in step from the server page does nothing until a host is typed")
    func theLogInStepNeedsAHost() async {
        let store = Support.makeStore(LoginFormFeature.State(currentPage: .server, host: ""), clock: TestClock())

        await store.send(.stepSelected(.credentials))
    }

    @Test("Tapping the Log in step with a host typed tests that server")
    func theLogInStepTestsATypedHost() async {
        let store = Support.makeStore(LoginFormFeature.State(currentPage: .server, host: "a b"), clock: TestClock())

        let step = await store.send(.stepSelected(.credentials))
        await store.receive(\.testConnectionButtonTapped) {
            $0.connectionPhase = .failure
            $0.errorMessage = L10n.Login.errorInvalidServer
            $0.invalidFieldsScope = .address
        }
        await step.cancel()
    }

    @Test("Tapping the step you are already on changes nothing", arguments: [
        LoginFormFeature.Page.server,
        .credentials,
    ])
    func theCurrentStepDoesNothing(page: LoginFormFeature.Page) async {
        let store = Support.makeStore(
            LoginFormFeature.State(currentPage: page, host: TestHost.nextExplorer),
            clock: TestClock()
        )

        await store.send(.stepSelected(page))
    }
}
