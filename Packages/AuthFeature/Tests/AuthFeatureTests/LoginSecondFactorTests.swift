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
@Suite("LoginFormFeature second factor")
struct LoginSecondFactorTests: LoginSecondFactorSupport {
    private typealias Support = LoginFormTestSupport
    private typealias Store = LoginFormTestSupport.Store

    // MARK: - Asking for the code

    @Test("regression NXTIOS-0095: a right password on a 2FA account opens the code page and logs it without a problem")
    func secondFactorRequiredOpensCodePage() async throws {
        let clock = TestClock()
        let calls = LockIsolated<[String]>([])
        let store = Support.makeStore(Support.credentialsState(), clock: clock) {
            $0.authClient.login = { url, identifier, password in
                calls.withValue { $0.append("\(url.absoluteString)|\(identifier)|\(password)") }
                throw AuthClientError.secondFactorRequired
            }
        }

        await store.send(.continueButtonTapped) { $0.submitPhase = .submitting }
        await clock.advance(by: .seconds(0.25))
        await store.receive(\.secondFactorRequested) { $0.submitPhase = .codeRequired }
        await clock.advance(by: .seconds(0.5))
        await store.receive(\.advanceToSecondFactor) {
            $0.submitPhase = .idle
            $0.currentPage = .secondFactor
        }
        let serverURL = try Support.url(TestHost.nextExplorerURLString)
        await store.receive(.secondFactor(.opened(serverURL))) { $0.secondFactor.serverURL = serverURL }

        #expect(calls.value == ["\(TestHost.nextExplorerURLString)|\(TestUser.asmith)|\(TestAccount.password)"])
        #expect(store.state.diagnostics.entries == [
            Support.entry("sign in: sending, name username shaped, 6 characters, password set"),
            Support.entry("sign in: password accepted, server asks for a second factor code"),
        ])
        #expect(!store.state.diagnostics.hasProblem)
    }

    // MARK: - Sending the code

    struct CodeSignInCase: Sendable {
        let mode: LoginFormFeature.CodeMode
        let typed: String
        let sentCode: String
        let sendingLog: String
    }

    @Test(
        "The trimmed code is sent as typed and the user is handed to the app",
        arguments: [
            CodeSignInCase(
                mode: .authenticator,
                typed: "  123456 ",
                sentCode: TestAccount.totpCode,
                sendingLog: "code: sending, 6 digits"
            ),
            CodeSignInCase(
                mode: .recovery,
                typed: SampleSecret.recoveryCode,
                sentCode: SampleSecret.recoveryCode,
                sendingLog: "code: sending, other, 11 characters"
            ),
            CodeSignInCase(
                mode: .recovery,
                typed: " 2HSMP-G9ZSJ ",
                sentCode: SampleSecret.recoveryCode,
                sendingLog: "code: sending, other, 11 characters"
            ),
        ]
    )
    func codeSignsIn(_ testCase: CodeSignInCase) async throws {
        let clock = TestClock()
        let calls = LockIsolated<[SecondFactorTOTPCall]>([])
        let store = Support
            .makeStore(secondFactorState(code: testCase.typed, mode: testCase.mode), clock: clock) { [user] in
                $0.authClient.loginTOTP = { url, code in
                    calls.withValue { $0.append(SecondFactorTOTPCall(url: url.absoluteString, code: code)) }
                    return user
                }
            }

        await store.send(.secondFactor(.codeSubmitButtonTapped)) { $0.secondFactor.phase = .submitting }
        try await Support.finishSuccessfulSubmit(store, clock: clock, user: user, viaSecondFactor: true)

        #expect(calls.value == [SecondFactorTOTPCall(url: TestHost.nextExplorerURLString, code: testCase.sentCode)])
        #expect(store.state.diagnostics.entries == [
            Support.entry(testCase.sendingLog),
            Support.entry("sign in: signed in"),
        ])
    }

    @Test("A code check clears the last error and its highlighted fields and logs the code's shape")
    func codeCheckClearsTheError() async throws {
        let clock = TestClock()
        var state = secondFactorState(code: TestAccount.totpCode)
        state.errorMessage = TestValue.outdated
        state.invalidFieldsScope = .identifierAndPassword
        let store = Support.makeStore(state, clock: clock) { [user] in
            $0.authClient.loginTOTP = { _, _ in user }
        }

        await store.send(.secondFactor(.codeSubmitButtonTapped)) {
            $0.secondFactor.phase = .submitting
            $0.errorMessage = nil
            $0.invalidFieldsScope = nil
        }
        #expect(store.state.diagnostics.entries == [Support.entry("code: sending, 6 digits")])
        try await Support.finishSuccessfulSubmit(store, clock: clock, user: user, viaSecondFactor: true)
    }

    struct CodeFailureCase: Sendable {
        let mode: LoginFormFeature.CodeMode
        let code: String
        let error: AuthClientError
        let message: String
        let expectedCode: String
        let expectedMode: LoginFormFeature.CodeMode
        let sendingLog: String
        let resultLog: String
    }

    @Test(
        "A refused code shows a readable message, keeps or clears what was typed, and the log says why",
        arguments: [
            // Six boxes of a wrong code are cleared, not left to erase one by one.
            CodeFailureCase(
                mode: .authenticator, code: TestAccount.invalidTotpCode, error: .invalidCode,
                message: L10n.Login.errorInvalidCode,
                expectedCode: "", expectedMode: .authenticator,
                sendingLog: "code: sending, 6 digits", resultLog: "code: code rejected by the server"
            ),
            // A wrong recovery code is kept, so a typo can be fixed.
            CodeFailureCase(
                mode: .recovery, code: "2HSMP-G9ZSX", error: .invalidCode, message: L10n.Login.errorInvalidCode,
                expectedCode: "2HSMP-G9ZSX", expectedMode: .recovery,
                sendingLog: "code: sending, other, 11 characters", resultLog: "code: code rejected by the server"
            ),
            CodeFailureCase(
                mode: .authenticator, code: TestAccount.totpCode, error: .rateLimited,
                message: L10n.Login.errorRateLimited,
                expectedCode: TestAccount.totpCode, expectedMode: .authenticator,
                sendingLog: "code: sending, 6 digits",
                resultLog: "code: server answered 429, too many attempts or account locked"
            ),
            CodeFailureCase(
                mode: .authenticator, code: TestAccount.totpCode, error: .network(TestFailure.offline),
                message: L10n.Login.errorUnreachable,
                expectedCode: TestAccount.totpCode, expectedMode: .authenticator,
                sendingLog: "code: sending, 6 digits", resultLog: "code: network error: offline"
            ),
        ]
    )
    func codeFailure(_ testCase: CodeFailureCase) async {
        let clock = TestClock()
        let store = Support.makeStore(secondFactorState(code: testCase.code, mode: testCase.mode), clock: clock) {
            $0.authClient.loginTOTP = { [error = testCase.error] _, _ in throw error }
        }

        await store.send(.secondFactor(.codeSubmitButtonTapped)) { $0.secondFactor.phase = .submitting }
        await clock.advance(by: .seconds(0.25))
        await store.receive(.secondFactor(.delegate(.failed(testCase.error)))) {
            $0.secondFactor.phase = .failure
            $0.errorMessage = testCase.message
            $0.secondFactor.code = testCase.expectedCode
            $0.secondFactor.codeMode = testCase.expectedMode
        }
        await Support.revealError(store, clock: clock, message: testCase.message)
        await Support.expireCodeError(store, clock: clock)

        #expect(store.state.diagnostics.entries == [
            Support.entry(testCase.sendingLog),
            Support.entry(testCase.resultLog, isProblem: true),
        ])
        #expect(store.state.password == Self.password)
    }

    struct ExpiredCase: Sendable {
        let mode: LoginFormFeature.CodeMode
        let code: String
        let sendingLog: String
    }

    @Test(
        "A sign in the server no longer waits on sends the user back to the password page with the failure, clearing the code",
        arguments: [
            ExpiredCase(mode: .authenticator, code: TestAccount.totpCode, sendingLog: "code: sending, 6 digits"),
            ExpiredCase(mode: .recovery, code: "2HSMP-G9ZSX", sendingLog: "code: sending, other, 11 characters"),
        ]
    )
    func expiredCodeReturnsToThePassword(_ testCase: ExpiredCase) async {
        let clock = TestClock()
        let store = Support.makeStore(secondFactorState(code: testCase.code, mode: testCase.mode), clock: clock) {
            $0.authClient.loginTOTP = { _, _ in throw AuthClientError.secondFactorExpired }
        }

        await store.send(.secondFactor(.codeSubmitButtonTapped)) { $0.secondFactor.phase = .submitting }
        await clock.advance(by: .seconds(0.25))
        await store.receive(.secondFactor(.delegate(.failed(.secondFactorExpired)))) {
            $0.submitPhase = .failure
            $0.errorMessage = L10n.Login.errorSecondFactorExpired
            $0.currentPage = .credentials
            $0.secondFactor = SecondFactorFeature.State()
        }
        await Support.revealError(
            store,
            clock: clock,
            message: L10n.Login.errorSecondFactorExpired,
            highlighting: LoginFormFeature.InvalidFieldHighlight.none
        )
        await Support.expireSubmitError(store, clock: clock)

        #expect(store.state.diagnostics.entries == [
            Support.entry(testCase.sendingLog),
            Support.entry("code: server no longer has a sign in waiting for a code", isProblem: true),
        ])
        #expect(store.state.password == Self.password)
    }

    @Test("A password sign in started during an expired code's failure beat keeps its own phase when the beat ends")
    func passwordSignInDuringTheExpiredBeat() async {
        let clock = TestClock()
        let store = Support.makeStore(secondFactorState(code: TestAccount.totpCode), clock: clock) {
            $0.authClient.loginTOTP = { _, _ in throw AuthClientError.secondFactorExpired }
            $0.authClient.login = { _, _, _ in
                try await suspendUntilCancelled()
                throw AuthClientError.secondFactorRequired
            }
        }

        await store.send(.secondFactor(.codeSubmitButtonTapped)) { $0.secondFactor.phase = .submitting }
        await clock.advance(by: .seconds(0.25))
        await store.receive(.secondFactor(.delegate(.failed(.secondFactorExpired)))) {
            $0.submitPhase = .failure
            $0.errorMessage = L10n.Login.errorSecondFactorExpired
            $0.currentPage = .credentials
            $0.secondFactor = SecondFactorFeature.State()
        }
        await store.send(.continueButtonTapped) {
            $0.submitPhase = .submitting
            $0.errorMessage = nil
        }
        await clock.advance(by: .seconds(1))
        await store.send(.backButtonTapped) {
            $0.submitPhase = .idle
            $0.currentPage = .server
            $0.authStatus = nil
        }
        await store.receive(\.certificate.lookUpRequested)
    }

    struct BlockedSubmitCase: Sendable {
        let page: LoginFormFeature.Page
        let code: String
    }

    @Test(
        "A blank code, or a code submitted outside the code page, is never sent",
        arguments: [
            BlockedSubmitCase(page: .secondFactor, code: ""),
            BlockedSubmitCase(page: .secondFactor, code: TestValue.shortCode),
            BlockedSubmitCase(page: .secondFactor, code: TestValue.blank),
            BlockedSubmitCase(page: .secondFactor, code: "\n"),
            BlockedSubmitCase(page: .credentials, code: TestAccount.totpCode),
        ]
    )
    func blockedSubmitIsIgnored(_ testCase: BlockedSubmitCase) async {
        let state = secondFactorState(code: testCase.code, page: testCase.page)
        let calls = LockIsolated(0)
        let store = Support.makeStore(state, clock: TestClock()) { [user] in
            $0.authClient.loginTOTP = { _, _ in
                calls.withValue { $0 += 1 }
                return user
            }
        }

        await store.send(.secondFactor(.codeSubmitButtonTapped))

        #expect(calls.value == 0)
        #expect(store.state.diagnostics.entries.isEmpty)
    }

    @Test("A second tap while the code is being checked does not send it twice")
    func doubleTapSendsOnce() async throws {
        let clock = TestClock()
        let calls = LockIsolated<[SecondFactorTOTPCall]>([])
        let store = Support.makeStore(secondFactorState(code: TestAccount.totpCode), clock: clock) { [user] in
            $0.authClient.loginTOTP = { url, code in
                calls.withValue { $0.append(SecondFactorTOTPCall(url: url.absoluteString, code: code)) }
                return user
            }
        }

        await store.send(.secondFactor(.codeSubmitButtonTapped)) { $0.secondFactor.phase = .submitting }
        await store.send(.secondFactor(.codeSubmitButtonTapped))
        try await Support.finishSuccessfulSubmit(store, clock: clock, user: user, viaSecondFactor: true)

        #expect(calls.value == [SecondFactorTOTPCall(url: TestHost.nextExplorerURLString, code: TestAccount.totpCode)])
    }

    // MARK: - The field

    struct CodeInput: Sendable {
        let mode: LoginFormFeature.CodeMode
        let typed: String
        let expected: String
    }

    @Test(
        "The authenticator field keeps ASCII digits only, capped at six, and a recovery code keeps its letters and dash, capped at 32",
        arguments: [
            CodeInput(mode: .authenticator, typed: "12a", expected: "12"),
            CodeInput(mode: .authenticator, typed: "12 34", expected: "1234"),
            CodeInput(mode: .authenticator, typed: "123-45", expected: TestValue.shortCode),
            CodeInput(mode: .authenticator, typed: "abc", expected: ""),
            CodeInput(mode: .authenticator, typed: "\u{0663}\u{0664}5", expected: "5"),
            CodeInput(mode: .authenticator, typed: String(repeating: "1", count: 500), expected: "111111"),
            CodeInput(mode: .recovery, typed: SampleSecret.recoveryCode, expected: SampleSecret.recoveryCode),
            CodeInput(
                mode: .recovery,
                typed: String(repeating: "A", count: 500),
                expected: String(repeating: "A", count: 32)
            ),
        ]
    )
    func codeFieldFiltersAndCaps(_ input: CodeInput) async {
        // A check already running keeps a sixth digit from submitting, so only the filter and cap are seen.
        // The field starts with a code already in it, so an input that filters down to nothing still changes it.
        let store = Support.makeStore(
            secondFactorState(code: "9", mode: input.mode, submitPhase: .submitting),
            clock: TestClock()
        )

        await store.send(.secondFactor(.binding(.set(\.code, input.typed)))) { $0.secondFactor.code = input.expected }
    }
}
