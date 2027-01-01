import AuthClient
@testable import AuthFeature
import ComposableArchitecture
import CoreModels
import Foundation
import Localization
import Testing
import TestUtils

@MainActor
@Suite("LoginFormFeature timed effects", .isolatedDependencies)
struct LoginFormTimingTests {
    private typealias Support = LoginFormTestSupport

    // MARK: - Error reveal

    @Test("A message that is cleared before the page settles is never shown, and the borders never light up")
    func clearedErrorIsNeverRevealed() async {
        let clock = TestClock()
        var state = Support.credentialsState()
        state.submitPhase = .submitting
        let store = Support.makeStore(state, clock: clock)

        await store.send(.submitFailed(.invalidCredentials)) {
            $0.submitPhase = .failure
            $0.errorMessage = L10n.Login.errorInvalidCredentials
            $0.invalidFieldsScope = .identifierAndPassword
        }
        await clock.advance(by: .seconds(0.3))
        await store.send(.binding(.set(\.password, "retyped"))) {
            $0.password = "retyped"
            $0.errorMessage = nil
            $0.invalidFieldsScope = nil
        }
        await Support.expireSubmitError(store, clock: clock)
    }

    @Test("A second message replaces the first before it was shown, and only the second is revealed")
    func secondErrorReplacesTheFirst() async {
        let clock = TestClock()
        var state = Support.credentialsState()
        state.submitPhase = .submitting
        let store = Support.makeStore(state, clock: clock)

        await store.send(.submitFailed(.rateLimited)) {
            $0.submitPhase = .failure
            $0.errorMessage = L10n.Login.errorRateLimited
        }
        await clock.advance(by: .seconds(0.3))
        await store.send(.submitFailed(.invalidCredentials)) {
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
    }

    @Test("A refused address turns only the address field red")
    func refusedAddressMarksTheAddress() async {
        let clock = TestClock()
        let store = Support.makeStore(LoginFormFeature.State(), clock: clock)

        await store.send(.testConnectionButtonTapped) {
            $0.connectionPhase = .failure
            $0.errorMessage = L10n.Login.errorInvalidServer
            $0.invalidFieldsScope = .address
        }
        await Support.revealError(store, clock: clock, message: L10n.Login.errorInvalidServer, highlighting: .address)
        await clock.advance(by: .seconds(1))
        await store.receive(\.revertToIdle) { $0.connectionPhase = .idle }
    }

    // MARK: - Focus

    struct CredentialsFocusCase: Sendable {
        let isLocked: Bool
        let identifier: String
        let expected: LoginFormFeature.FocusField
    }

    @Test(
        "Once the page settles an empty identifier takes the focus; a filled one or a locked sign in hands it to the password",
        arguments: [
            CredentialsFocusCase(isLocked: false, identifier: "", expected: .identifier),
            CredentialsFocusCase(isLocked: false, identifier: TestUser.asmith, expected: .password),
            CredentialsFocusCase(isLocked: true, identifier: "", expected: .password),
        ]
    )
    func credentialsFocusFollowsTheSettledPage(_ testCase: CredentialsFocusCase) async {
        let clock = TestClock()
        let store = Support.makeStore(Support.credentialsState(identifier: testCase.identifier), clock: clock)

        await store.send(.credentialsPageAppeared(isLocked: testCase.isLocked))
        await clock.advance(by: .seconds(0.4))
        await store.receive(.credentialsFocusDelayElapsed(isLocked: testCase.isLocked)) {
            $0.focusedField = testCase.expected
        }
    }

    @Test("A single sign on only server has no field to focus")
    func singleSignOnOnlyPageTakesNoFocus() async {
        var state = Support.credentialsState()
        state.authStatus = AuthStatus(localEnabled: false, oidcEnabled: true)
        let store = Support.makeStore(state, clock: TestClock())

        await store.send(.credentialsPageAppeared(isLocked: false))
    }

    @Test("Leaving the credentials page before it settles cancels the focus")
    func leavingCancelsTheCredentialsFocus() async {
        let clock = TestClock()
        let store = Support.makeStore(Support.credentialsState(), clock: clock)

        await store.send(.credentialsPageAppeared(isLocked: false))
        await store.send(.backButtonTapped) {
            $0.currentPage = .server
            $0.authStatus = nil
        }
        await store.receive(\.certificate.lookUpRequested)
        await clock.advance(by: .seconds(0.4))
    }

    @Test("The code field loses focus at once and gets it back after the page settles")
    func codeFieldFocusIsDelayed() async {
        let clock = TestClock()
        var state = Support.credentialsState()
        state.currentPage = .secondFactor
        state.secondFactor = SecondFactorFeature.State(
            serverURL: URL(string: TestHost.nextExplorerURLString),
            isCodeFocused: true
        )
        let store = Support.makeStore(state, clock: clock)

        await store.send(.secondFactor(.focusRequested)) { $0.secondFactor.isCodeFocused = false }
        await clock.advance(by: .seconds(0.4))
        await store.receive(\.secondFactor.focusDelayElapsed) { $0.secondFactor.isCodeFocused = true }
    }

    @Test("Switching the code mode twice in a row restarts the wait, so the focus returns once")
    func repeatedCodeFocusRequestsRestartTheWait() async {
        let clock = TestClock()
        var state = Support.credentialsState()
        state.currentPage = .secondFactor
        state.secondFactor.serverURL = URL(string: TestHost.nextExplorerURLString)
        let store = Support.makeStore(state, clock: clock)

        await store.send(.secondFactor(.focusRequested))
        await clock.advance(by: .seconds(0.3))
        await store.send(.secondFactor(.focusRequested))
        await clock.advance(by: .seconds(0.4))
        await store.receive(\.secondFactor.focusDelayElapsed) { $0.secondFactor.isCodeFocused = true }
    }

    @Test("A code focus that arrives after the user went back to the password page is dropped")
    func lateCodeFocusIsIgnored() async {
        let clock = TestClock()
        let store = Support.makeStore(Support.credentialsState(), clock: clock)

        await store.send(.secondFactor(.focusRequested))
        await clock.advance(by: .seconds(0.4))
        await store.receive(\.secondFactor.focusDelayElapsed)
    }

    // MARK: - Keyboard

    struct KeyboardCase: Sendable {
        let submission: LoginFormFeature.KeyboardSubmission
        let expected: LoginFormFeature.Action
    }

    @Test(
        "Each sign in button maps to its own action",
        arguments: [
            KeyboardCase(submission: .testConnection, expected: .testConnectionButtonTapped),
            KeyboardCase(submission: .signIn, expected: .continueButtonTapped),
            KeyboardCase(submission: .singleSignOn, expected: .ssoButtonTapped),
        ]
    )
    func keyboardSubmissionMapsToItsAction(_ testCase: KeyboardCase) {
        #expect(testCase.submission.action == testCase.expected)
    }

    @Test("A button tapped over the keyboard acts once the keyboard has left, not before")
    func buttonActsAfterTheKeyboardLeaves() async {
        let clock = TestClock()
        let store = Support.makeStore(LoginFormFeature.State(), clock: clock)

        await store.send(.submitAfterKeyboardDismissed(.signIn))
        await clock.advance(by: .seconds(0.2))
        await clock.advance(by: .seconds(0.05))
        await store.receive(\.continueButtonTapped)
    }

    @Test("A raised animation speed shortens the wait for the keyboard, as it did for the view")
    func keyboardWaitFollowsTheAnimationSpeed() async {
        let clock = TestClock()
        let store = Support.makeStore(LoginFormFeature.State(), clock: clock) { $0.motionSpeed = { 5 } }

        await store.send(.submitAfterKeyboardDismissed(.signIn))
        await clock.advance(by: .seconds(0.05))
        await store.receive(\.continueButtonTapped)
    }

    @Test("Going back while the keyboard is leaving drops the pending button action")
    func goingBackDropsThePendingKeyboardSubmission() async {
        let clock = TestClock()
        let store = Support.makeStore(LoginFormFeature.State(), clock: clock)

        await store.send(.submitAfterKeyboardDismissed(.signIn))
        await store.send(.backButtonTapped)
        await store.receive(\.certificate.lookUpRequested)
        await clock.advance(by: .seconds(0.5))
    }

    // MARK: - Local network

    @Test("Showing the address page nudges the local network prompt once per appearance")
    func addressPageNudgesLocalNetwork() async {
        let nudges = LockIsolated(0)
        let store = Support.makeStore(LoginFormFeature.State(), clock: TestClock()) {
            $0.localNetworkPrimer = { nudges.withValue { $0 += 1 } }
        }

        await store.send(.serverPageAppeared)
        await store.finish()

        #expect(nudges.value == 1)
    }
}
