import AuthClient
@testable import AuthFeature
import ComposableArchitecture
import CoreModels
import Foundation
import Localization
import SampleData
import Testing
import TestUtils

@MainActor
@Suite("LoginFormFeature second factor field and log")
struct LoginSecondFactorLogTests: LoginSecondFactorSupport {
    private typealias Support = LoginFormTestSupport
    private typealias Store = LoginFormTestSupport.Store

    @Test("The sixth digit sends the code without a tap")
    func sixthDigitSubmits() async throws {
        let clock = TestClock()
        let calls = LockIsolated<[SecondFactorTOTPCall]>([])
        let store = Support.makeStore(secondFactorState(), clock: clock) { [user] in
            $0.authClient.loginTOTP = { url, code in
                calls.withValue { $0.append(SecondFactorTOTPCall(url: url.absoluteString, code: code)) }
                return user
            }
        }

        await store.send(.secondFactor(.binding(.set(\.code, TestValue.shortCode)))) {
            $0.secondFactor.code = TestValue.shortCode
        }
        #expect(calls.value.isEmpty)

        await store.send(.secondFactor(.binding(.set(\.code, TestAccount.totpCode)))) {
            $0.secondFactor.code = TestAccount.totpCode
        }
        await store.receive(.secondFactor(.codeSubmitButtonTapped)) { $0.secondFactor.phase = .submitting }
        try await Support.finishSuccessfulSubmit(store, clock: clock, user: user, viaSecondFactor: true)

        #expect(calls.value == [SecondFactorTOTPCall(url: TestHost.nextExplorerURLString, code: TestAccount.totpCode)])
    }

    struct NoAutoSubmitCase: Sendable {
        let mode: LoginFormFeature.CodeMode
        let phase: LoginFormFeature.SubmitPhase
        let typed: String
    }

    @Test(
        "Typing never sends a recovery code, and never sends a second check while one is running",
        arguments: [
            NoAutoSubmitCase(mode: .recovery, phase: .idle, typed: SampleSecret.recoveryCode),
            NoAutoSubmitCase(mode: .authenticator, phase: .submitting, typed: TestAccount.totpCode),
        ]
    )
    func typingDoesNotSend(_ testCase: NoAutoSubmitCase) async {
        let calls = LockIsolated(0)
        let store = Support.makeStore(
            secondFactorState(mode: testCase.mode, submitPhase: testCase.phase),
            clock: TestClock()
        ) { [user] in
            $0.authClient.loginTOTP = { _, _ in
                calls.withValue { $0 += 1 }
                return user
            }
        }

        await store
            .send(.secondFactor(.binding(.set(\.code, testCase.typed)))) { $0.secondFactor.code = testCase.typed }

        #expect(calls.value == 0)
    }

    @Test("The toggle swaps between the authenticator code and a recovery code, clearing what was typed and any error")
    func toggleCodeMode() async {
        var state = secondFactorState(code: "123")
        state.errorMessage = TestValue.outdated
        let store = Support.makeStore(state, clock: TestClock())

        await store.send(.secondFactor(.toggleCodeModeButtonTapped)) {
            $0.secondFactor.codeMode = .recovery
            $0.secondFactor.code = ""
            $0.errorMessage = nil
        }
        await store.send(.secondFactor(.toggleCodeModeButtonTapped)) { $0.secondFactor.codeMode = .authenticator }
    }

    @Test("Toggling the mode cancels the pending dismissal of the error it cleared")
    func toggleCancelsErrorDismissal() async {
        let clock = TestClock()
        let store = Support.makeStore(secondFactorState(code: TestAccount.invalidTotpCode), clock: clock) {
            $0.authClient.loginTOTP = { _, _ in throw AuthClientError.invalidCode }
        }

        await store.send(.secondFactor(.codeSubmitButtonTapped)) { $0.secondFactor.phase = .submitting }
        await clock.advance(by: .seconds(0.25))
        await store.receive(.secondFactor(.delegate(.failed(.invalidCode)))) {
            $0.secondFactor.phase = .failure
            $0.errorMessage = L10n.Login.errorInvalidCode
            $0.secondFactor.code = ""
        }
        await store.send(.secondFactor(.toggleCodeModeButtonTapped)) {
            $0.secondFactor.codeMode = .recovery
            $0.errorMessage = nil
        }
        await Support.expireCodeError(store, clock: clock)

        await clock.advance(by: .seconds(10))
        await store.finish()
    }

    // MARK: - Leaving the page

    @Test("Back from the code page returns to the password page, clears the code and keeps the password")
    func backReturnsToCredentials() async {
        var state = secondFactorState(code: "123", mode: .recovery, submitPhase: .failure)
        state.errorMessage = TestValue.outdated
        state.invalidFieldsScope = .identifierAndPassword
        let store = Support.makeStore(state, clock: TestClock())

        await store.send(.secondFactorBackButtonTapped) {
            $0.currentPage = .credentials
            $0.secondFactor = SecondFactorFeature.State()
            $0.errorMessage = nil
            $0.invalidFieldsScope = nil
        }
        await store.receive(\.secondFactor.closed)
    }

    @Test("cancellation: a code check still running when the user goes back never lands on the screen")
    func backCancelsInFlightCheck() async {
        let clock = TestClock()
        let store = Support.makeStore(secondFactorState(code: TestAccount.totpCode), clock: clock) { [user] in
            $0.authClient.loginTOTP = { _, _ in user }
        }

        await store.send(.secondFactor(.codeSubmitButtonTapped)) { $0.secondFactor.phase = .submitting }
        await store.send(.secondFactorBackButtonTapped) {
            $0.currentPage = .credentials
            $0.secondFactor = SecondFactorFeature.State()
        }
        await store.receive(\.secondFactor.closed)

        await clock.advance(by: .seconds(10))
        await store.finish()
    }

    // MARK: - The sign in log

    @Test("the log of a whole 2FA sign in holds no password, name, code or address")
    func logNeverHoldsWhatWasTyped() async {
        let clock = TestClock()
        let store = Support
            .makeStore(secondFactorState(code: SampleSecret.recoveryCode, mode: .recovery), clock: clock) {
                $0.authClient
                    .loginTOTP = { _, _ in
                        throw AuthClientError.network("Could not connect to \(TestHost.nextExplorer)")
                    }
            }

        await store.send(.secondFactor(.codeSubmitButtonTapped)) { $0.secondFactor.phase = .submitting }
        await clock.advance(by: .seconds(0.25))
        await store
            .receive(.secondFactor(.delegate(.failed(.network("Could not connect to \(TestHost.nextExplorer)"))))) {
                $0.secondFactor.phase = .failure
                $0.errorMessage = L10n.Login.errorUnreachable
            }
        await Support.revealError(store, clock: clock, message: L10n.Login.errorUnreachable)
        await Support.expireCodeError(store, clock: clock)

        #expect(store.state.diagnostics.entries == [
            Support.entry("code: sending, other, 11 characters"),
            Support.entry("code: network error: Could not connect to <server>", isProblem: true),
        ])
        expectNoSecrets(in: store, extra: ["2HSMP"])
    }

    @Test(
        "a password sign in logs the shape of the name and whether a password was set, never their text, stamped with the injected date"
    )
    func signInLogsShapes() async {
        let clock = TestClock()
        let store = Support.makeStore(Support.credentialsState(), clock: clock) {
            $0.authClient.login = { _, _, _ in throw AuthClientError.invalidCredentials }
        }

        await store.send(.continueButtonTapped) { $0.submitPhase = .submitting }
        await clock.advance(by: .seconds(0.25))
        await store.receive(\.submitFailed) {
            $0.submitPhase = .failure
            $0.errorMessage = L10n.Login.errorInvalidCredentials
            $0.invalidFieldsScope = .identifierAndPassword
        }
        await Support.revealError(
            store,
            clock: clock,
            message: L10n.Login.errorInvalidCredentials,
            highlighting: .identifierAndPassword
        )
        await Support.expireSubmitError(store, clock: clock)

        #expect(store.state.diagnostics.entries == [
            Support.entry("sign in: sending, name username shaped, 6 characters, password set"),
            Support.entry(
                "sign in: rejected: server answered 401, no account matches that name and password",
                isProblem: true
            ),
        ])
        expectNoSecrets(in: store)
    }

    @Test("a failed connection test is logged as a problem")
    func connectionFailureIsLogged() async {
        let clock = TestClock()
        let store = Support.makeStore(LoginFormFeature.State(host: TestHost.nextExplorer), clock: clock) {
            $0.authClient.fetchStatus = { _ in throw AuthClientError.server(statusCode: 502) }
        }

        await store.send(.testConnectionButtonTapped) { $0.connectionPhase = .testing }
        await clock.advance(by: .seconds(0.25))
        await store.receive(\.testConnectionResponse.failure) {
            $0.connectionPhase = .failure
            $0.errorMessage = L10n.Login.errorServer(502)
        }
        await store.receive(\.certificate.lookUpRequested)
        await Support.revealError(store, clock: clock, message: L10n.Login.errorServer(502))
        await clock.advance(by: .seconds(1))
        await store.receive(\.revertToIdle) { $0.connectionPhase = .idle }

        #expect(store.state.diagnostics.entries == [
            Support.entry("connecting: https, default port"),
            Support.entry("server status: server answered 502", isProblem: true),
        ])
    }

    @Test("a successful connection test logs what the server offers and is not a problem")
    func connectionSuccessIsLogged() async {
        let clock = TestClock()
        let store = Support.makeStore(LoginFormFeature.State(host: TestHost.nextExplorer), clock: clock) {
            $0.authClient.fetchStatus = { _ in Support.passwordOnly }
        }

        await store.send(.testConnectionButtonTapped) { $0.connectionPhase = .testing }
        await clock.advance(by: .seconds(0.25))
        await store.receive(\.testConnectionResponse.success) {
            $0.connectionPhase = .success
            $0.authStatus = Support.passwordOnly
        }
        await store.receive(\.certificate.lookUpRequested)
        await clock.advance(by: .seconds(0.5))
        await store.receive(\.advanceToCredentials) { $0.currentPage = .credentials }

        #expect(store.state.diagnostics.entries == [
            Support.entry("connecting: https, default port"),
            Support.entry("server status: password sign in on, single sign on off, redirected to https false"),
        ])
    }

    @Test("an account already added after the code returns to the credentials page with the error")
    func accountAlreadyAddedAfterCodeReturnsToCredentials() async throws {
        let clock = TestClock()
        let store = Support.makeStore(secondFactorState(code: TestAccount.totpCode), clock: clock)

        let added = try AccountSummary(
            id: Self.identifier,
            username: Self.identifier,
            serverURL: #require(URL(string: TestHost.nextExplorerURLString)),
            isActive: false
        )
        await store.send(.accountAlreadyAdded(added)) {
            $0.alreadyAdded = added
            $0.currentPage = .credentials
            $0.secondFactor = SecondFactorFeature.State()
            $0.errorMessage = L10n.Login.errorAccountAlreadyAdded(Self.identifier)
        }
        await store.receive(\.secondFactor.closed)
        await Support.revealError(
            store,
            clock: clock,
            message: L10n.Login.errorAccountAlreadyAdded(Self.identifier),
            highlighting: LoginFormFeature.InvalidFieldHighlight.none
        )
    }
}
