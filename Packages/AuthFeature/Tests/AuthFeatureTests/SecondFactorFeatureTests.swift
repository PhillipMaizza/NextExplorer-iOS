import AuthClient
@testable import AuthFeature
import ComposableArchitecture
import CoreModels
import Foundation
import Testing
import TestUtils

@MainActor
@Suite("SecondFactorFeature", .isolatedDependencies)
struct SecondFactorFeatureTests {
    private let user = User(id: "1", username: TestUser.asmith, email: nil, roles: [])
    private let url = URL(string: TestHost.nextExplorerURLString)

    private func state(
        code: String = "",
        mode: LoginFormFeature.CodeMode = .authenticator,
        page: LoginFormFeature.Page = .secondFactor,
        phase: LoginFormFeature.SubmitPhase = .idle,
        serverURL: URL? = URL(string: TestHost.nextExplorerURLString)
    ) -> SecondFactorFeature.State {
        SecondFactorFeature.State(
            code: code,
            codeMode: mode,
            currentPage: page,
            submitPhase: phase,
            errorMessage: nil,
            invalidFieldsScope: nil,
            focusedField: nil,
            serverURL: serverURL,
            diagnostics: LoginDiagnostics()
        )
    }

    private func store(
        _ state: SecondFactorFeature.State,
        clock: TestClock<Duration> = TestClock(),
        loginTOTP: @escaping @Sendable (URL, String) async throws -> User = { _, _ in
            throw AuthClientError.network("unused")
        }
    ) -> TestStoreOf<SecondFactorFeature> {
        TestStore(initialState: state) {
            SecondFactorFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.loginLogDate = { MockDate.date }
            $0.authClient.loginTOTP = loginTOTP
        }
    }

    @Test("An authenticator code keeps ASCII digits capped at six and sends itself on the sixth")
    func authenticatorCodeSubmitsOnTheSixthDigit() async {
        let user = user
        let store = store(state(code: "12a3"), loginTOTP: { _, _ in user })
        await store.send(.codeEdited) { $0.code = "123" }

        let clock = TestClock()
        let sending = self.store(state(code: TestAccount.totpCode), clock: clock, loginTOTP: { _, _ in user })
        await sending.send(.codeEdited)
        await sending.receive(.codeSubmitButtonTapped) { $0.submitPhase = .submitting }
        await clock.advance(by: .seconds(0.25))
        await sending.receive(.delegate(.signedIn(user, url!)))
    }

    @Test("A sixth digit typed while a check runs, or into a recovery code, sends nothing")
    func noAutoSubmit() async {
        let running = store(state(code: TestAccount.totpCode, phase: .submitting))
        await running.send(.codeEdited)

        let recovery = store(state(code: String(repeating: "A", count: 40), mode: .recovery))
        await recovery.send(.codeEdited) { $0.code = String(repeating: "A", count: 32) }
    }

    @Test("The toggle swaps the code mode both ways, clearing the code and the error")
    func toggleCodeMode() async {
        var initial = state(code: "123")
        initial.errorMessage = "old"
        let store = store(initial)
        await store.send(.toggleCodeModeTapped) {
            $0.codeMode = .recovery
            $0.code = ""
            $0.errorMessage = nil
        }
        await store.send(.toggleCodeModeTapped) { $0.codeMode = .authenticator }
    }

    @Test(
        "A tap off the code page, during a check, with no code or with no server does nothing",
        arguments: [
            (LoginFormFeature.Page.credentials, LoginFormFeature.SubmitPhase.idle, TestAccount.totpCode, true),
            (.secondFactor, .submitting, TestAccount.totpCode, true),
            (.secondFactor, .idle, "  ", true),
            (.secondFactor, .idle, TestAccount.totpCode, false),
        ]
    )
    func submitGuards(
        page: LoginFormFeature.Page,
        phase: LoginFormFeature.SubmitPhase,
        code: String,
        hasServer: Bool
    ) async {
        let store = store(state(code: code, page: page, phase: phase, serverURL: hasServer ? url : nil))
        await store.send(.codeSubmitButtonTapped)
    }

    @Test("A code the server accepts hands the user to the form after the minimum spinner time")
    func submitSucceeds() async {
        let clock = TestClock()
        let user = user
        let sent = LockIsolated<[String]>([])
        let store = store(state(code: " \(TestAccount.totpCode) "), clock: clock) { _, code in
            sent.withValue { $0.append(code) }
            return user
        }
        await store.send(.codeSubmitButtonTapped) { $0.submitPhase = .submitting }
        await clock.advance(by: .seconds(0.25))
        await store.receive(.delegate(.signedIn(user, url!)))
        #expect(sent.value == [TestAccount.totpCode])
        #expect(store.state.diagnostics.entries.count == 1)
    }

    @Test("A refused code reports the error and clears the code only where the rules say so")
    func submitFails() async {
        let clock = TestClock()
        let store = store(state(code: TestAccount.totpCode), clock: clock) { _, _ in throw AuthClientError.invalidCode }
        await store.send(.codeSubmitButtonTapped) { $0.submitPhase = .submitting }
        await clock.advance(by: .seconds(0.25))
        await store.receive(.codeRejected(.invalidCode)) { $0.code = "" }
        await store.receive(.delegate(.failed(.invalidCode)))
    }

    @Test("A wrong code in recovery mode keeps what was typed")
    func recoveryKeepsTheCode() async {
        let store = store(state(code: "2HSMP-G9ZSX", mode: .recovery))
        await store.send(.codeRejected(.invalidCode))
        await store.receive(.delegate(.failed(.invalidCode)))
    }

    @Test("An expired sign in clears the code and goes back to the authenticator mode")
    func expiredResetsTheMode() async {
        let store = store(state(code: "2HSMP-G9ZSX", mode: .recovery))
        await store.send(.codeRejected(.secondFactorExpired)) {
            $0.code = ""
            $0.codeMode = .authenticator
        }
        await store.receive(.delegate(.failed(.secondFactorExpired)))
    }

    @Test("Any other error leaves the code alone")
    func otherErrorsKeepTheCode() async {
        let store = store(state(code: TestAccount.totpCode))
        await store.send(.codeRejected(.rateLimited))
        await store.receive(.delegate(.failed(.rateLimited)))
    }

    @Test("Focus is dropped at once and lands on the code field once the page has settled")
    func focusAfterThePageSettles() async {
        let clock = TestClock()
        var initial = state()
        initial.focusedField = .identifier
        let store = store(initial, clock: clock)
        await store.send(.focusRequested) { $0.focusedField = nil }
        await clock.advance(by: .seconds(0.4))
        await store.receive(.focusDelayElapsed) { $0.focusedField = .code }
    }

    @Test("A second focus request restarts the wait, and a page the user already left takes no focus")
    func focusRestartsAndChecksThePage() async {
        let clock = TestClock()
        let store = store(state(page: .credentials), clock: clock)
        await store.send(.focusRequested)
        await clock.advance(by: .seconds(0.2))
        await store.send(.focusRequested)
        await clock.advance(by: .seconds(0.4))
        await store.receive(.focusDelayElapsed)
    }

    @Test("The delegate needs no handling in the child")
    func delegateIsInert() async {
        let store = store(state())
        await store.send(.delegate(.failed(.rateLimited)))
    }
}
