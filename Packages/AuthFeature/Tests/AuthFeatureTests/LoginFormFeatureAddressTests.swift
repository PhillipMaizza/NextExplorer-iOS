import AuthClient
@testable import AuthFeature
import ComposableArchitecture
import CoreModels
import Foundation
import Localization
import Testing
import TestUtils

@MainActor
@Suite("LoginFormFeature address and reset", .isolatedDependencies)
struct LoginFormFeatureAddressTests {
    private typealias Support = LoginFormTestSupport
    private typealias Store = LoginFormTestSupport.Store

    private var dirtyState: LoginFormFeature.State {
        LoginFormFeature.State(
            currentPage: .secondFactor,
            connectionPhase: .success,
            host: Support.host,
            code: TestAccount.totpCode,
            codeMode: .recovery,
            submitPhase: .failure,
            oidcPhase: .success,
            errorMessage: TestValue.outdated,
            invalidFieldsScope: .identifierAndPassword,
            authStatus: Support.passwordOnly
        )
    }

    @Test("A manual scheme pick sticks while typing, until the field is cleared")
    func manualSchemePickSticks() async {
        let store = Support.makeStore(LoginFormFeature.State(), clock: TestClock())

        await store.send(.schemeChanged(.http)) {
            $0.scheme = .http
            $0.isSchemeSetByUser = true
        }
        await store.send(.hostChanged(LoginFormConstants.nasHost)) { $0.host = LoginFormConstants.nasHost }
        await store.send(.hostChanged(LoginFormConstants.nasLocalHost)) { $0.host = LoginFormConstants.nasLocalHost }

        await store.send(.hostChanged("")) {
            $0.host = ""
            $0.isSchemeSetByUser = false
        }
        await store.send(.hostChanged(TestHost.example)) {
            $0.host = TestHost.example
            $0.scheme = .https
        }
    }

    @Test("regression: picking https after typing an IP keeps the address")
    func switchingSchemeKeepsHost() async {
        let store = Support.makeStore(LoginFormFeature.State(), clock: TestClock())

        await store.send(.hostChanged("192.168.1.187:3662")) {
            $0.host = "192.168.1.187:3662"
            $0.scheme = .http
        }
        await store.send(.schemeChanged(.https)) {
            $0.scheme = .https
            $0.isSchemeSetByUser = true
        }
        await store.send(.hostChanged("192.168.1.187:36621")) { $0.host = "192.168.1.187:36621" }
    }

    @Test("regression: a typed scheme prefix gives way to the picker")
    func switchingSchemeDropsTypedPrefix() async {
        let store = Support.makeStore(LoginFormFeature.State(), clock: TestClock())

        await store.send(.hostChanged(LoginFormConstants.boxURLString)) {
            $0.host = LoginFormConstants.boxURLString
            $0.scheme = .http
        }
        await store.send(.schemeChanged(.https)) {
            $0.host = LoginFormConstants.boxHostWithPort
            $0.scheme = .https
            $0.isSchemeSetByUser = true
        }
    }

    struct ResetCase: Sendable {
        let action: LoginFormFeature.Action
        let expectedHost: String
    }

    @Test(
        "Editing the address or pressing back starts the handshake over",
        arguments: [
            ResetCase(
                action: .hostChanged(LoginFormConstants.changedHostPath),
                expectedHost: LoginFormConstants.changedHostPath
            ),
            ResetCase(action: .backButtonTapped, expectedHost: TestHost.nextExplorer),
        ]
    )
    func addressEditOrBackResetsTheForm(_ testCase: ResetCase) async {
        let store = Support.makeStore(dirtyState, clock: TestClock())

        await store.send(testCase.action) {
            $0.host = testCase.expectedHost
            $0.currentPage = .server
            $0.connectionPhase = .idle
            $0.code = ""
            $0.codeMode = .authenticator
            $0.submitPhase = .idle
            $0.oidcPhase = .idle
            $0.errorMessage = nil
            $0.invalidFieldsScope = nil
            $0.authStatus = nil
        }
    }

    @Test("regression: the field reporting the same address again does not cancel a connection test")
    func unchangedHostKeepsTestRunning() async {
        let clock = TestClock()
        let gate = AsyncGate()
        let store = Support.makeStore(LoginFormFeature.State(host: Support.host), clock: clock) {
            $0.authClient.fetchStatus = { _ in
                try await gate.wait()
                return Support.passwordOnly
            }
        }

        await store.send(.testConnectionButtonTapped) { $0.connectionPhase = .testing }
        await store.send(.hostChanged(Support.host))

        gate.open()
        await clock.advance(by: .seconds(0.25))
        await store.receive(\.testConnectionResponse.success) {
            $0.connectionPhase = .success
            $0.authStatus = Support.passwordOnly
        }
        await clock.advance(by: .seconds(0.5))
        await store.receive(\.advanceToCredentials) { $0.currentPage = .credentials }
    }

    @Test("regression: changing the host cancels an in-flight test so a stale response cannot land later")
    func hostChangeCancelsInFlightTestConnection() async {
        let clock = TestClock()
        let store = Support.makeStore(LoginFormFeature.State(host: "old.example.com"), clock: clock) {
            $0.authClient.fetchStatus = { _ in Support.passwordOnly }
        }

        await store.send(.testConnectionButtonTapped) { $0.connectionPhase = .testing }
        await store.send(.hostChanged(LoginFormConstants.newHost)) {
            $0.host = LoginFormConstants.newHost
            $0.connectionPhase = .idle
        }

        await clock.advance(by: .seconds(5))
        await store.finish()
    }

    @Test("The scheme menu and the server info sheet are one state", arguments: [
        (LoginFormFeature.Presented?.none, LoginFormFeature.Presented?.some(.schemeMenu)),
        (LoginFormFeature.Presented?.some(.schemeMenu), LoginFormFeature.Presented?.some(.serverInfo)),
        (LoginFormFeature.Presented?.some(.serverInfo), LoginFormFeature.Presented?.none),
    ])
    func presentedChanges(from start: LoginFormFeature.Presented?, to next: LoginFormFeature.Presented?) async {
        var state = LoginFormFeature.State()
        state.presented = start
        let store = TestStore(initialState: state) { LoginFormFeature() }
        await store.send(.presentedChanged(next)) {
            $0.presented = next
        }
    }
}
