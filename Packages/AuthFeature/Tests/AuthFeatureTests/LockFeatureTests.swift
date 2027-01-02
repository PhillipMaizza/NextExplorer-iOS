import AuthClient
@testable import AuthFeature
import ComposableArchitecture
import CoreModels
import Foundation
import Localization
import NXTSwiftUI
import Testing
import TestUtils

@MainActor
@Suite("Lock screen", .isolatedDependencies)
struct LockFeatureTests {
    private typealias Store = TestStore<LockFeature.State, LockFeature.Action>

    private let serverURL = URL(string: TestHost.nextExplorerURLString) ?? URL(fileURLWithPath: "/")
    private let user = LoginFormTestSupport.user

    private func lockState(_ authMode: AuthMode, email: String? = nil) -> LockFeature.State {
        LockFeature.State(account: AccountSummary(
            id: SessionCredentials.accountID(serverURL: serverURL, username: TestAccount.username),
            username: TestAccount.username,
            serverURL: serverURL,
            isActive: true,
            email: email,
            authMode: authMode,
            requireSignIn: RequireSignIn(),
            isLocked: true
        ))
    }

    private func makeStore(
        _ state: LockFeature.State,
        configure: (inout DependencyValues) -> Void = { _ in }
    ) -> Store {
        TestStore(initialState: state) {
            LockFeature()
        } withDependencies: {
            $0.continuousClock = TestClock()
            $0.loginLogDate = { MockDate.date }
            configure(&$0)
        }
    }

    @Test("Sign in with SSO runs a private browser session against the locked server and hands the user up")
    func ssoUnlocks() async {
        let sessions = LockIsolated<[OIDCBrowserSession]>([])
        let store = makeStore(lockState(.oidc)) { [user] in
            $0.authClient.loginOIDC = { _, session in
                sessions.withValue { $0.append(session) }
                return user
            }
        }

        await store.send(.ssoButtonTapped) { $0.ssoPhase = .signingIn }
        await store.receive(\.ssoResponse) { $0.ssoPhase = .idle }
        await store.receive(\.delegate.signedIn)

        #expect(sessions.value == [.ephemeral])
    }

    @Test("Closing the SSO sheet shows nothing, a failed SSO shows the error")
    func ssoFailures() async {
        let store = makeStore(lockState(.oidc)) {
            $0.authClient.loginOIDC = { _, _ in throw AuthClientError.oidcCancelled }
        }

        await store.send(.ssoButtonTapped) { $0.ssoPhase = .signingIn }
        await store.receive(\.ssoResponse) { $0.ssoPhase = .idle }

        store.dependencies.authClient.loginOIDC = { _, _ in throw AuthClientError.oidcFailed(TestSession.cookieValue) }
        await store.send(.ssoButtonTapped) { $0.ssoPhase = .signingIn }
        await store.receive(\.ssoResponse.failure) {
            $0.ssoPhase = .idle
            $0.problem = .signInFailed(.oidcFailed(TestSession.cookieValue))
        }
    }

    @Test("Sign in prefills the email over the username, since a username can name several accounts")
    func signInPrefillsEmail() async {
        let store = makeStore(lockState(.local, email: TestAccount.email)) {
            $0.authClient.fetchStatus = { _ in
                try await suspendUntilCancelled()
                return LoginFormTestSupport.passwordOnly
            }
        }
        let url = serverURL

        await store.send(.signInButtonTapped) {
            var login = LoginFormFeature.State(
                scheme: .https,
                host: TestHost.nextExplorer,
                identifier: TestAccount.email
            )
            login.browserSession = .ephemeral
            login.address = .fixed
            $0.signIn = login
        }
        await store.receive(\.signIn.presented.testConnectionButtonTapped) {
            $0.signIn?.connectionPhase = .testing
            $0.signIn?.diagnostics.record(
                "connecting: \(LoginDiagnostics.describe(server: url))",
                at: MockDate.date
            )
        }
        await store.send(.signIn(.dismiss)) { $0.signIn = nil }
        await store.send(.signInSheetDismissed)
    }

    @Test("Sign in opens the login form on the locked server and account, in a private browser session")
    func signInPrefills() async {
        let store = makeStore(lockState(.local)) {
            $0.authClient.fetchStatus = { _ in
                try await suspendUntilCancelled()
                return LoginFormTestSupport.passwordOnly
            }
        }
        let url = serverURL

        await store.send(.signInButtonTapped) {
            var login = LoginFormFeature.State(
                scheme: .https,
                host: TestHost.nextExplorer,
                identifier: TestAccount.username
            )
            login.browserSession = .ephemeral
            login.address = .fixed
            $0.signIn = login
        }
        await store.receive(\.signIn.presented.testConnectionButtonTapped) {
            $0.signIn?.connectionPhase = .testing
            $0.signIn?.diagnostics.record(
                "connecting: \(LoginDiagnostics.describe(server: url))",
                at: MockDate.date
            )
        }
        await store.send(.signIn(.dismiss)) { $0.signIn = nil }
        await store.send(.signInSheetDismissed)
    }

    @Test("A password sign in waits for the sheet to close before it hands the user up")
    func signInWaitsForDismiss() async {
        var state = lockState(.local)
        state.signIn = LoginFormFeature.State(host: TestHost.nextExplorer)
        let store = makeStore(state)

        await store.send(.signIn(.presented(.delegate(.authenticated(user, serverURL))))) { [user, serverURL] in
            $0.pendingSignIn = LockFeature.SignedIn(user: user, serverURL: serverURL)
            $0.signIn = nil
        }
        await store.send(.signInSheetDismissed) { $0.pendingSignIn = nil }
        await store.receive(\.delegate.signedIn)
    }

    @Test("The hand-off is ready only once the sheet is gone and a sign in waits")
    func handoffReadiness() {
        var state = lockState(.local)
        #expect(!state.isSignInHandoffReady)

        state.signIn = LoginFormFeature.State(host: TestHost.nextExplorer)
        state.pendingSignIn = LockFeature.SignedIn(user: user, serverURL: serverURL)
        #expect(!state.isSignInHandoffReady)

        state.signIn = nil
        #expect(state.isSignInHandoffReady)

        state.pendingSignIn = nil
        #expect(!state.isSignInHandoffReady)
    }

    @Test("Sign in inside the lock screen hands the user up at once, so its flood runs into the app")
    func inlineSignInHandsUpAtOnce() async {
        var state = lockState(.local)
        state.signIn = LoginFormFeature.State(host: TestHost.nextExplorer)
        state.signInHost = .inline
        let store = makeStore(state)

        await store.send(.signIn(.presented(.delegate(.authenticated(user, serverURL)))))
        await store.receive(\.delegate.signedIn)
    }

    @Test("Inline sign in starts on the locked server, and another account refused starts it over")
    func inlineSignInRestartsAfterOtherAccount() async {
        let store = makeStore(lockState(.local)) {
            $0.authClient.fetchStatus = { _ in
                try await suspendUntilCancelled()
                return LoginFormTestSupport.passwordOnly
            }
        }
        let url = serverURL
        var login = LoginFormFeature.State(
            scheme: .https,
            host: TestHost.nextExplorer,
            identifier: TestAccount.username
        )
        login.browserSession = .ephemeral
        login.address = .fixed

        await store.send(.inlineSignInStarted) { [login] in
            $0.signInHost = .inline
            $0.signIn = login
        }
        await store.receive(\.signIn.presented.testConnectionButtonTapped) {
            $0.signIn?.connectionPhase = .testing
            $0.signIn?.diagnostics.record(
                "connecting: \(LoginDiagnostics.describe(server: url))",
                at: MockDate.date
            )
        }
        await store.send(.otherAccountRefused) { [login] in
            $0.signIn = login
            $0.problem = .otherAccount
        }
        await store.receive(\.signIn.presented.testConnectionButtonTapped) {
            $0.signIn?.connectionPhase = .testing
            $0.signIn?.diagnostics.record(
                "connecting: \(LoginDiagnostics.describe(server: url))",
                at: MockDate.date
            )
        }
        await store.send(.signIn(.dismiss)) { $0.signIn = nil }
    }

    @Test("Change beside the server asks to add an account, but not while signing out")
    func changeServer() async {
        let store = makeStore(lockState(.local))

        await store.send(.changeServerButtonTapped)
        await store.receive(\.delegate.addAccountRequested, nil)
        await store.send(.addAccountButtonTapped(on: TestHost.serverURL))
        await store.receive(\.delegate.addAccountRequested, TestHost.serverURL)
        await store.send(.signOutButtonTapped) { $0.signOut = .confirming }
        await store.send(.signOutConfirmed) { $0.signOut = .running }
        await store.receive(\.delegate.signOutRequested)
        await store.send(.changeServerButtonTapped)
    }

    @Test("Sign out asks first, then hands the request up, and a failure shows the problem")
    func signOut() async {
        let store = makeStore(lockState(.local))

        await store.send(.signOutButtonTapped) { $0.signOut = .confirming }
        await store.send(.signOutCancelled) { $0.signOut = .idle }
        await store.send(.signOutButtonTapped) { $0.signOut = .confirming }
        await store.send(.signOutConfirmed) { $0.signOut = .running }
        await store.receive(\.delegate.signOutRequested)
        await store.send(.signOutFailed) {
            $0.signOut = .idle
            $0.problem = .signOutFailed
        }
    }

    @Test("A switch the keychain refuses is reported on the lock")
    func switchFailed() async {
        let store = makeStore(lockState(.local))

        await store.send(.switchFailed) { $0.problem = .switchFailed }
    }

    @Test("Picking another saved account on the lock asks to switch, picking the locked one does nothing")
    func accountPickedSwitches() async {
        let state = lockState(.local)
        @Shared(.inMemory(AccountSummary.sharedKey)) var accounts: [AccountSummary] = []
        var other = state.account
        other.id = TestValue.other
        other.isLocked = false
        $accounts.withLock { $0 = [state.account, other] }
        let store = makeStore(state)

        #expect(store.state.switchableAccounts.map(\.id) == [state.account.id, TestValue.other])
        #expect(store.state.otherSwitchableAccounts.map(\.id) == [TestValue.other])
        await store.send(.accountButtonTapped(state.account.id))
        await store.send(.accountButtonTapped(TestValue.other))
        await store.receive(\.delegate, .switchAccount(TestValue.other))
    }

    @Test("A single saved account: no switcher on the phone lock, the sidebar still lists it")
    func singleAccountHidesList() {
        let state = lockState(.local)
        @Shared(.inMemory(AccountSummary.sharedKey)) var accounts: [AccountSummary] = []
        $accounts.withLock { $0 = [state.account] }

        #expect(state.switchableAccounts.isEmpty && state.otherSwitchableAccounts.isEmpty)
        #expect(state.listedAccounts == [state.account])
    }

    @Test("The account list opens, hands Add Account on as it closes, and closes on a pick")
    func accountList() async {
        let store = makeStore(lockState(.local))

        await store.send(.accountListButtonTapped) { $0.accountList = .open }
        await store.send(.accountListAddButtonTapped) { $0.accountList = .closingToAdd }
        await store.send(.accountListDismissed) {
            $0.accountList = .leftForAdd
            $0.addAccountCard = .shown
        }
        await store.send(.addAccountRowButtonTapped) { $0.accountList = .closed }
        await store.send(.accountListButtonTapped) { $0.accountList = .open }
        await store.send(.accountButtonTapped(store.state.account.id)) { $0.accountList = .closed }
    }

    @Test("A system dismissal closes an open account list, but leaves one that is handing over to Add Account")
    func accountListSheetDismissal() async {
        let store = makeStore(lockState(.local))

        await store.send(.accountListButtonTapped) { $0.accountList = .open }
        await store.send(.binding(.set(\.isAccountListOpen, false))) { $0.accountList = .closed }
        await store.send(.accountListDismissed)

        await store.send(.accountListButtonTapped) { $0.accountList = .open }
        await store.send(.accountListAddButtonTapped) { $0.accountList = .closingToAdd }
        await store.send(.binding(.set(\.isAccountListOpen, false)))
    }

    @Test("The inline Add Account row opens the add account card at once")
    func addAccountRowShowsTheCard() async {
        let store = makeStore(lockState(.local))

        await store.send(.addAccountRowButtonTapped) { $0.addAccountCard = .shown }
    }

    @Test("The inline sign in does not start for a single sign on account, or when one is already open")
    func inlineSignInGuards() async {
        let ssoStore = makeStore(lockState(.oidc))
        await ssoStore.send(.inlineSignInStarted)

        var running = lockState(.local)
        running.signIn = LoginFormFeature.State()
        let runningStore = makeStore(running)
        await runningStore.send(.inlineSignInStarted)
    }

    @Test("Cancelling the sign out alert from a system dismissal returns to idle, a running sign out stays")
    func signOutAlertDismissal() async {
        let store = makeStore(lockState(.local))

        await store.send(.signOutButtonTapped) { $0.signOut = .confirming }
        await store.send(.signOutCancelled) { $0.signOut = .idle }
        await store.send(.signOutButtonTapped) { $0.signOut = .confirming }
        await store.send(.signOutConfirmed) { $0.signOut = .running }
        await store.receive(\.delegate.signOutRequested)
        await store.send(.signOutCancelled)
    }

    @Test(
        "While the inline sign in is on its way or has landed, the lock offers no way to another account",
        arguments: [LoginFormFeature.SubmitPhase.submitting, .success]
    )
    func runningInlineSignInHoldsTheLock(phase: LoginFormFeature.SubmitPhase) async {
        var state = lockState(.local)
        state.signIn = LoginFormFeature.State(host: TestHost.nextExplorer, submitPhase: phase)
        state.signInHost = .inline
        let store = makeStore(state)

        await store.send(.accountButtonTapped(TestAccountID.secondServerBob))
        await store.send(.signOutButtonTapped)
        await store.send(.addAccountButtonTapped(on: nil))
        await store.send(.changeServerButtonTapped)
    }
}

@MainActor
@Suite("Lock screen hover", .isolatedDependencies)
struct LockHoverTests {
    @Test("Hovering an account row or the add row is remembered, and leaving clears it")
    func hoverFollowsThePointer() async {
        let account = AccountSummary(
            id: TestAccount.username,
            username: TestAccount.username,
            serverURL: URL(fileURLWithPath: "/"),
            isActive: true,
            email: nil,
            authMode: .local,
            requireSignIn: RequireSignIn(),
            isLocked: true
        )
        let store = TestStore(initialState: LockFeature.State(account: account)) { LockFeature() }

        await store.send(.hoverChanged(.account(account.id))) { $0.hovered = .account(account.id) }
        await store.send(.hoverChanged(.addAccount)) { $0.hovered = .addAccount }
        await store.send(.hoverChanged(nil)) { $0.hovered = nil }
    }
}
