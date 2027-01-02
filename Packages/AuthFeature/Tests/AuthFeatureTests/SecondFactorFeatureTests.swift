import AuthClient
@testable import AuthFeature
import ComposableArchitecture
import CoreModels
import Foundation
import SampleData
import Testing
import TestUtils

@MainActor
@Suite("SecondFactorFeature", .isolatedDependencies)
struct SecondFactorFeatureTests {
    private nonisolated static let serverURL = URL(string: TestHost.nextExplorerURLString)
    private let user = User(id: "1", username: TestUser.asmith, email: nil, roles: [])

    private func state(
        code: String = "",
        mode: LoginFormFeature.CodeMode = .authenticator,
        phase: LoginFormFeature.SubmitPhase = .idle,
        serverURL: URL? = Self.serverURL
    ) -> SecondFactorFeature.State {
        SecondFactorFeature.State(serverURL: serverURL, code: code, codeMode: mode, phase: phase)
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
            $0.authClient.loginTOTP = loginTOTP
        }
    }

    // MARK: - The field

    struct EditCase: Sendable {
        let mode: LoginFormFeature.CodeMode
        let phase: LoginFormFeature.SubmitPhase
        let typed: String
        let expected: String
    }

    @Test(
        "Typing filters and caps the code in the same step, and sends nothing short of a sixth digit on an idle authenticator",
        arguments: [
            EditCase(mode: .authenticator, phase: .idle, typed: "12a3", expected: "123"),
            EditCase(mode: .authenticator, phase: .idle, typed: "12 34", expected: "1234"),
            EditCase(mode: .authenticator, phase: .idle, typed: "123-45", expected: TestValue.shortCode),
            EditCase(mode: .authenticator, phase: .idle, typed: "abc", expected: ""),
            EditCase(mode: .authenticator, phase: .idle, typed: "\u{0663}\u{0664}5", expected: "5"),
            EditCase(
                mode: .authenticator,
                phase: .submitting,
                typed: String(repeating: "1", count: 500),
                expected: "111111"
            ),
            EditCase(
                mode: .recovery,
                phase: .idle,
                typed: SampleSecret.recoveryCode,
                expected: SampleSecret.recoveryCode
            ),
            EditCase(
                mode: .authenticator,
                phase: .submitting,
                typed: TestAccount.totpCode,
                expected: TestAccount.totpCode
            ),
            EditCase(
                mode: .authenticator,
                phase: .failure,
                typed: TestAccount.totpCode,
                expected: TestAccount.totpCode
            ),
            EditCase(
                mode: .recovery,
                phase: .idle,
                typed: String(repeating: "A", count: 500),
                expected: String(repeating: "A", count: 32)
            ),
        ]
    )
    func typingFiltersWithoutSending(_ testCase: EditCase) async {
        let store = store(state(code: "9", mode: testCase.mode, phase: testCase.phase))
        await store.send(.binding(.set(\.code, testCase.typed))) { $0.code = testCase.expected }
    }

    @Test("The sixth authenticator digit sends the code without a tap")
    func sixthDigitSubmits() async throws {
        let clock = TestClock()
        let user = user
        let serverURL = try #require(Self.serverURL)
        let store = store(state(), clock: clock) { _, _ in user }

        await store.send(.binding(.set(\.code, TestAccount.totpCode))) { $0.code = TestAccount.totpCode }
        await store.receive(.codeSubmitButtonTapped) { $0.phase = .submitting }
        await clock.advance(by: .seconds(0.25))
        await store.receive(.delegate(.signedIn(user, serverURL))) { $0.phase = .success }
    }

    @Test("The toggle swaps the code mode both ways and clears the code")
    func toggleCodeMode() async {
        let store = store(state(code: "123"))
        await store.send(.toggleCodeModeButtonTapped) {
            $0.codeMode = .recovery
            $0.code = ""
        }
        await store.send(.toggleCodeModeButtonTapped) { $0.codeMode = .authenticator }
    }

    // MARK: - Opening and closing

    @Test("Opening the page for a server starts it clean")
    func openedStartsClean() async throws {
        let serverURL = try #require(Self.serverURL)
        let store = store(state(code: "123", mode: .recovery, phase: .failure, serverURL: nil))
        await store.send(.opened(serverURL)) {
            $0 = SecondFactorFeature.State(serverURL: serverURL)
        }
    }

    @Test("cancellation: closing the page stops a running check, a failure beat and a focus wait")
    func closedCancelsEverything() async {
        let clock = TestClock()
        let user = user
        let store = store(state(code: TestAccount.totpCode), clock: clock) { _, _ in user }

        await store.send(.codeSubmitButtonTapped) { $0.phase = .submitting }
        await store.send(.delegate(.failed(.rateLimited))) { $0.phase = .failure }
        await store.send(.focusRequested)
        await store.send(.closed)

        await clock.advance(by: .seconds(10))
        await store.finish()
    }

    // MARK: - Sending the code

    struct BlockedSubmitCase: Sendable {
        let phase: LoginFormFeature.SubmitPhase
        let code: String
        let isOpen: Bool
    }

    @Test(
        "A tap on a closed page, during a check or its failure beat, or with no code sends nothing",
        arguments: [
            BlockedSubmitCase(phase: .idle, code: TestAccount.totpCode, isOpen: false),
            BlockedSubmitCase(phase: .submitting, code: TestAccount.totpCode, isOpen: true),
            BlockedSubmitCase(phase: .failure, code: TestAccount.totpCode, isOpen: true),
            BlockedSubmitCase(phase: .idle, code: TestValue.blank, isOpen: true),
        ]
    )
    func submitGuards(_ testCase: BlockedSubmitCase) async {
        let store = store(state(
            code: testCase.code,
            phase: testCase.phase,
            serverURL: testCase.isOpen ? Self.serverURL : nil
        ))
        await store.send(.codeSubmitButtonTapped)
    }

    @Test("A code the server accepts is sent trimmed and reports the user after the minimum spinner time")
    func submitSucceeds() async throws {
        let clock = TestClock()
        let user = user
        let serverURL = try #require(Self.serverURL)
        let sent = LockIsolated<[String]>([])
        let store = store(state(code: " \(TestAccount.totpCode) "), clock: clock) { _, code in
            sent.withValue { $0.append(code) }
            return user
        }

        await store.send(.codeSubmitButtonTapped) { $0.phase = .submitting }
        await clock.advance(by: .seconds(0.25))
        await store.receive(.delegate(.signedIn(user, serverURL))) { $0.phase = .success }
        #expect(sent.value == [TestAccount.totpCode])
    }

    @Test("cancellation: a second check started once the first is no longer shown replaces it, so one answer lands")
    func secondSubmitCancelsTheFirst() async throws {
        let clock = TestClock()
        let user = user
        let serverURL = try #require(Self.serverURL)
        let store = store(state(code: TestAccount.totpCode), clock: clock) { _, _ in user }

        await store.send(.codeSubmitButtonTapped) { $0.phase = .submitting }
        await store.send(.failureDisplayElapsed) { $0.phase = .idle }
        await store.send(.codeSubmitButtonTapped) { $0.phase = .submitting }
        await clock.advance(by: .seconds(0.25))
        await store.receive(.delegate(.signedIn(user, serverURL))) { $0.phase = .success }
    }

    struct RefusalCase: Sendable {
        let mode: LoginFormFeature.CodeMode
        let code: String
        let error: AuthClientError
        let expected: SecondFactorFeature.State
    }

    @Test(
        "A refused code fails the check in one step, clears what the rules say, and settles back to idle",
        arguments: [
            RefusalCase(
                mode: .authenticator, code: TestAccount.totpCode, error: .invalidCode,
                expected: SecondFactorFeature.State(serverURL: Self.serverURL, phase: .failure)
            ),
            RefusalCase(
                mode: .recovery, code: SampleSecret.recoveryCode, error: .invalidCode,
                expected: SecondFactorFeature.State(
                    serverURL: Self.serverURL, code: SampleSecret.recoveryCode, codeMode: .recovery, phase: .failure
                )
            ),
            RefusalCase(
                mode: .authenticator, code: TestAccount.totpCode, error: .rateLimited,
                expected: SecondFactorFeature.State(
                    serverURL: Self.serverURL,
                    code: TestAccount.totpCode,
                    phase: .failure
                )
            ),
        ]
    )
    func refusedCode(_ testCase: RefusalCase) async {
        let clock = TestClock()
        let store = store(
            state(code: testCase.code, mode: testCase.mode),
            clock: clock
        ) { [error = testCase.error] _, _ in
            throw error
        }

        await store.send(.codeSubmitButtonTapped) { $0.phase = .submitting }
        await clock.advance(by: .seconds(0.25))
        await store.receive(.delegate(.failed(testCase.error))) { $0 = testCase.expected }
        await clock.advance(by: .seconds(1))
        await store.receive(.failureDisplayElapsed) { $0.phase = .idle }
    }

    @Test("A sign in the server no longer waits on closes the page clean, leaving the failure to the form")
    func expiredClosesThePage() async {
        let clock = TestClock()
        let store = store(state(code: SampleSecret.recoveryCode, mode: .recovery), clock: clock) { _, _ in
            throw AuthClientError.secondFactorExpired
        }

        await store.send(.codeSubmitButtonTapped) { $0.phase = .submitting }
        await clock.advance(by: .seconds(0.25))
        await store.receive(.delegate(.failed(.secondFactorExpired))) { $0 = SecondFactorFeature.State() }
        await clock.advance(by: .seconds(10))
        await store.finish()
    }

    // MARK: - Focus

    @Test("Focus is dropped at once and lands on the code field once the page has settled")
    func focusAfterThePageSettles() async {
        let clock = TestClock()
        var initial = state()
        initial.isCodeFocused = true
        let store = store(initial, clock: clock)

        await store.send(.focusRequested) { $0.isCodeFocused = false }
        await clock.advance(by: .seconds(0.4))
        await store.receive(.focusDelayElapsed) { $0.isCodeFocused = true }
    }

    @Test("A second focus request restarts the wait, and a page already closed takes no focus")
    func focusRestartsAndChecksThePage() async {
        let clock = TestClock()
        let store = store(state(serverURL: nil), clock: clock)

        await store.send(.focusRequested)
        await clock.advance(by: .seconds(0.2))
        await store.send(.focusRequested)
        await clock.advance(by: .seconds(0.4))
        await store.receive(.focusDelayElapsed)
    }

    @Test("The mode cannot change while a code is being checked")
    func theModeStaysWhileChecking() async {
        let store = store(state(code: SampleSecret.recoveryCode, phase: .submitting))
        await store.send(.toggleCodeModeButtonTapped)
    }
}
