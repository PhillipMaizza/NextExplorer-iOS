import AuthClient
@testable import AuthFeature
import ComposableArchitecture
import CoreModels
import Foundation
import Localization
import Testing
import TestUtils

@MainActor
@Suite("LoginFormFeature bindings and presentation", .isolatedDependencies)
struct LoginFormBindingTests {
    private typealias Support = LoginFormTestSupport

    @Test("Picking the scheme that is already selected still counts as the user's choice and resets the connection")
    func repickingTheSameSchemeResetsTheConnection() async {
        let store = Support.makeStore(
            LoginFormFeature.State(connectionPhase: .success, scheme: .https, host: TestHost.nextExplorer),
            clock: TestClock()
        )

        await store.send(.binding(.set(\.scheme, .https))) {
            $0.schemeChoice = .chosen($0.scheme)
            $0.connectionPhase = .idle
        }
        await store.receive(\.certificate.lookUpRequested)
    }

    @Test("A paste onto an address that is already at its cap changes nothing and keeps the connection")
    func pastingOntoACappedAddressIsIgnored() async {
        let cappedHost = String(repeating: "a", count: 2048)
        let store = Support.makeStore(
            LoginFormFeature.State(connectionPhase: .success, host: cappedHost),
            clock: TestClock()
        )

        await store.send(.binding(.set(\.host, cappedHost + "b")))
    }

    enum Credential: Sendable {
        case identifier
        case password
    }

    @Test(
        "Editing the identifier or the password clears the refused sign in's message and red borders",
        arguments: [Credential.identifier, Credential.password]
    )
    func editingACredentialClearsTheSubmitError(_ credential: Credential) async {
        var state = Support.credentialsState()
        state.errorMessage = L10n.Login.errorInvalidCredentials
        state.invalidFieldsScope = .identifierAndPassword
        let store = Support.makeStore(state, clock: TestClock())
        let cleared = { (state: inout LoginFormFeature.State) in
            state.errorMessage = nil
            state.invalidFieldsScope = nil
        }

        switch credential {
        case .identifier:
            await store.send(.binding(.set(\.identifier, "changed"))) {
                $0.identifier = "changed"
                cleared(&$0)
            }
        case .password:
            await store.send(.binding(.set(\.password, "changed"))) {
                $0.password = "changed"
                cleared(&$0)
            }
        }
    }

    @Test("Setting a credential to the text it already holds keeps the message")
    func unchangedCredentialKeepsTheError() async {
        var state = Support.credentialsState()
        state.errorMessage = L10n.Login.errorInvalidCredentials
        let store = Support.makeStore(state, clock: TestClock())

        await store.send(.binding(.set(\.identifier, TestUser.asmith)))
        await store.send(.binding(.set(\.password, TestAccount.password)))
    }

    @Test("The server info sheet opens from its button and closes through its binding")
    func serverInfoOpensAndCloses() async {
        let store = Support.makeStore(LoginFormFeature.State(), clock: TestClock())

        await store.send(.serverInfoButtonTapped) { $0.presented = .serverInfo }
        await store.send(.binding(.set(\.presented, nil))) { $0.presented = nil }
    }

    @Test("The diagnostics sheet opens from its button and replaces the server info sheet")
    func diagnosticsReplacesServerInfo() async {
        var state = LoginFormFeature.State()
        state.presented = .serverInfo
        let store = Support.makeStore(state, clock: TestClock())

        await store.send(.diagnosticsButtonTapped) { $0.presented = .diagnostics }
        await store.send(.binding(.set(\.presented, nil))) { $0.presented = nil }
    }

    @Test("The scheme menu opens and closes through the same presented binding")
    func schemeMenuOpensAndCloses() async {
        let store = Support.makeStore(LoginFormFeature.State(), clock: TestClock())

        await store.send(.binding(.set(\.presented, .schemeMenu))) { $0.presented = .schemeMenu }
        await store.send(.binding(.set(\.presented, nil))) { $0.presented = nil }
    }
}
