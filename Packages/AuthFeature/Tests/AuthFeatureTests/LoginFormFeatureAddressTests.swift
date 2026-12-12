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
            secondFactor: SecondFactorFeature.State(
                serverURL: URL(string: Support.serverURL),
                code: TestAccount.totpCode,
                codeMode: .recovery
            ),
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

        await store.send(.binding(.set(\.scheme, .http))) {
            $0.scheme = .http
            $0.schemeChoice = .chosen($0.scheme)
        }
        await store.receive(\.certificate.lookUpRequested)
        await store.send(.binding(.set(\.host, LoginFormConstants.nasHost))) { $0.host = LoginFormConstants.nasHost }
        await store.receive(\.certificate.lookUpRequested)
        await store
            .send(.binding(.set(\.host, LoginFormConstants.nasLocalHost))) { $0.host = LoginFormConstants.nasLocalHost }
        await store.receive(\.certificate.lookUpRequested)

        await store.send(.binding(.set(\.host, ""))) {
            $0.host = ""
            $0.schemeChoice = .inferred($0.scheme)
        }
        await store.receive(\.certificate.lookUpRequested)
        await store.send(.binding(.set(\.host, TestHost.example))) {
            $0.host = TestHost.example
            $0.scheme = .https
        }
        await store.receive(\.certificate.lookUpRequested)
    }

    @Test("regression: picking https after typing an IP keeps the address")
    func switchingSchemeKeepsHost() async {
        let store = Support.makeStore(LoginFormFeature.State(), clock: TestClock())

        await store.send(.binding(.set(\.host, "192.168.1.187:3662"))) {
            $0.host = "192.168.1.187:3662"
            $0.scheme = .http
        }
        await store.receive(\.certificate.lookUpRequested)
        await store.send(.binding(.set(\.scheme, .https))) {
            $0.scheme = .https
            $0.schemeChoice = .chosen($0.scheme)
        }
        await store.receive(\.certificate.lookUpRequested)
        await store.send(.binding(.set(\.host, "192.168.1.187:36621"))) { $0.host = "192.168.1.187:36621" }
        await store.receive(\.certificate.lookUpRequested)
    }

    @Test("regression: a typed scheme prefix gives way to the picker")
    func switchingSchemeDropsTypedPrefix() async {
        let store = Support.makeStore(LoginFormFeature.State(), clock: TestClock())

        await store.send(.binding(.set(\.host, LoginFormConstants.boxURLString))) {
            $0.host = LoginFormConstants.boxURLString
            $0.scheme = .http
        }
        await store.receive(\.certificate.lookUpRequested)
        await store.send(.binding(.set(\.scheme, .https))) {
            $0.host = LoginFormConstants.boxHostWithPort
            $0.scheme = .https
            $0.schemeChoice = .chosen($0.scheme)
        }
        await store.receive(\.certificate.lookUpRequested)
    }

    struct ResetCase: Sendable {
        let action: LoginFormFeature.Action
        let expectedHost: String
    }

    @Test(
        "Editing the address or pressing back starts the handshake over",
        arguments: [
            ResetCase(
                action: .binding(.set(\.host, LoginFormConstants.changedHostPath)),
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
            $0.secondFactor = SecondFactorFeature.State()
            $0.submitPhase = .idle
            $0.oidcPhase = .idle
            $0.errorMessage = nil
            $0.invalidFieldsScope = nil
            $0.authStatus = nil
        }
        await store.receive(\.secondFactor.closed)
        await store.receive(\.certificate.lookUpRequested)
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
        await store.send(.binding(.set(\.host, Support.host)))

        gate.open()
        await clock.advance(by: .seconds(0.25))
        await store.receive(\.testConnectionResponse.success) {
            $0.connectionPhase = .success
            $0.authStatus = Support.passwordOnly
        }
        await store.receive(\.certificate.lookUpRequested)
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
        await store.send(.binding(.set(\.host, LoginFormConstants.newHost))) {
            $0.host = LoginFormConstants.newHost
            $0.connectionPhase = .idle
        }
        await store.receive(\.certificate.lookUpRequested)

        await clock.advance(by: .seconds(5))
        await store.finish()
    }
}
