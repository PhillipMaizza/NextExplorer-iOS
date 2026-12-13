import AuthClient
import ComposableArchitecture
import CoreModels
import DesignSystem
import Foundation
import SampleData

@Reducer
public struct LockFeature {
    public enum Hovered: Equatable, Sendable {
        case account(String)
        case addAccount
    }

    public enum AccountList: Equatable, Sendable {
        case closed
        case open
        case closingToAdd
        case leftForAdd
    }

    @ObservableState
    public struct State: Equatable {
        public var account: AccountSummary
        public var ssoPhase: SSOPhase = .idle
        public var problem: Problem?
        public var hovered: Hovered?
        public var accountList = AccountList.closed
        public var addAccountCard = AddAccountCardPhase.hidden
        public var signOut: ConfirmPhase = .idle
        @Presents public var signIn: LoginFormFeature.State?
        @SharedReader(.inMemory(AccountSummary.sharedKey)) public var accounts: [AccountSummary] = []
        var pendingSignIn: SignedIn?
        var signInHost: SignInHost = .sheet

        public init(account: AccountSummary) {
            self.account = account
        }

        public var shouldUnlockWithSSO: Bool {
            account.authMode == .oidc
        }

        public var switchableAccounts: [AccountSummary] {
            accounts.count > 1 ? accounts : []
        }

        public var otherSwitchableAccounts: [AccountSummary] {
            switchableAccounts.filter { $0.id != account.id }
        }

        public var listedAccounts: [AccountSummary] {
            accounts.isEmpty ? [account] : accounts
        }

        public var isAccountListOpen: Bool {
            get { accountList == .open }
            set {
                if !newValue, accountList == .open {
                    accountList = .closed
                }
            }
        }

        public var isBusy: Bool {
            ssoPhase == .signingIn || signOut.isRunning
        }
    }

    public enum SSOPhase: Equatable, Sendable {
        case idle
        case signingIn
    }

    public enum SignInHost: Equatable, Sendable {
        case sheet
        case inline
    }

    public enum Problem: Equatable, Sendable {
        case signInFailed(AuthClientError)
        case otherAccount
        case signOutFailed
        case switchFailed
    }

    public struct SignedIn: Equatable, Sendable {
        public let user: User
        public let serverURL: URL
    }

    public enum Action: BindableAction {
        case binding(BindingAction<State>)
        case ssoButtonTapped
        case ssoResponse(Result<User, AuthClientError>)
        case signInButtonTapped
        case inlineSignInStarted
        case changeServerButtonTapped
        case signIn(PresentationAction<LoginFormFeature.Action>)
        case signInSheetDismissed
        case signOutButtonTapped
        case signOutCancelled
        case signOutConfirmed
        case otherAccountRefused
        case signOutFailed
        case switchFailed
        case accountButtonTapped(String)
        case accountListButtonTapped
        case accountListAddButtonTapped
        case addAccountRowButtonTapped
        case accountListDismissed
        case hoverChanged(Hovered?)
        case addAccountButtonTapped(on: URL?)
        case delegate(Delegate)
    }

    @CasePathable
    public enum Delegate: Equatable, Sendable {
        case signedIn(User, URL)
        case signOutRequested
        case switchAccount(String)
        case addAccountRequested(on: URL?)
    }

    private enum CancelID {
        case sso
    }

    @Dependency(\.authClient) var authClient

    public init() {}

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding:
                return .none

            case .ssoButtonTapped:
                guard !state.isBusy else { return .none }
                state.ssoPhase = .signingIn
                state.problem = nil
                let authClient = authClient
                let serverURL = state.account.serverURL
                return .run { send in
                    let result = await LoginFormFeature.result {
                        try await authClient.loginOIDC(serverURL, .ephemeral)
                    }
                    await send(.ssoResponse(result))
                }
                .cancellable(id: CancelID.sso, cancelInFlight: true)

            case let .ssoResponse(.success(user)):
                state.ssoPhase = .idle
                return .send(.delegate(.signedIn(user, state.account.serverURL)))

            case let .ssoResponse(.failure(error)):
                state.ssoPhase = .idle
                if error != .oidcCancelled {
                    state.problem = .signInFailed(error)
                }
                return .none

            case .signInButtonTapped:
                return startSignIn(&state, host: .sheet)

            case .inlineSignInStarted:
                guard !state.shouldUnlockWithSSO, state.signIn == nil else { return .none }
                return startSignIn(&state, host: .inline)

            case .changeServerButtonTapped:
                guard !state.isBusy else { return .none }
                return .send(.delegate(.addAccountRequested(on: nil)))

            case let .addAccountButtonTapped(serverURL):
                guard !state.isBusy else { return .none }
                return .send(.delegate(.addAccountRequested(on: serverURL)))

            case let .signIn(.presented(.delegate(.authenticated(user, serverURL)))):
                guard state.signInHost == .sheet else {
                    return .send(.delegate(.signedIn(user, serverURL)))
                }
                state.pendingSignIn = SignedIn(user: user, serverURL: serverURL)
                state.signIn = nil
                return .none

            case .signInSheetDismissed:
                guard let signedIn = state.pendingSignIn else { return .none }
                state.pendingSignIn = nil
                return .send(.delegate(.signedIn(signedIn.user, signedIn.serverURL)))

            case .signOutButtonTapped:
                guard !state.isBusy else { return .none }
                state.signOut.ask()
                return .none

            case .signOutCancelled:
                state.signOut.cancel()
                return .none

            case .signOutConfirmed:
                guard state.signOut.isConfirming else { return .none }
                state.signOut = .running
                state.problem = nil
                return .send(.delegate(.signOutRequested))

            case .otherAccountRefused:
                state.ssoPhase = .idle
                guard state.signInHost == .inline, state.signIn != nil else {
                    state.problem = .otherAccount
                    return .none
                }
                let restart = startSignIn(&state, host: .inline)
                state.problem = .otherAccount
                return restart

            case .signOutFailed:
                state.signOut = .idle
                state.problem = .signOutFailed
                return .none

            case .switchFailed:
                state.problem = .switchFailed
                return .none

            case let .hoverChanged(hovered):
                state.hovered = hovered
                return .none

            case .accountListButtonTapped:
                guard !state.isBusy else { return .none }
                state.accountList = .open
                return .none

            case .accountListAddButtonTapped:
                state.accountList = .closingToAdd
                return .none

            case .accountListDismissed:
                guard state.accountList == .closingToAdd else {
                    state.accountList = .closed
                    return .none
                }
                state.accountList = .leftForAdd
                state.addAccountCard = .shown
                return .none

            case .addAccountRowButtonTapped:
                state.accountList = .closed
                state.addAccountCard = .shown
                return .none

            case let .accountButtonTapped(accountID):
                state.accountList = .closed
                guard accountID != state.account.id, !state.isBusy else { return .none }
                return .send(.delegate(.switchAccount(accountID)))

            case .signIn, .delegate:
                return .none
            }
        }
        .ifLet(\.$signIn, action: \.signIn) {
            LoginFormFeature()
        }
    }

    private func startSignIn(_ state: inout State, host: SignInHost) -> Effect<Action> {
        guard !state.isBusy else { return .none }
        state.problem = nil
        state.signInHost = host
        var signIn = LoginFormFeature.State(
            knownServer: state.account.serverURL,
            identifier: [state.account.email, state.account.username]
                .compactMap(\.self)
                .first { !$0.isEmpty } ?? ""
        )
        if host == .sheet {
            signIn.currentPage = .credentials
        }
        state.signIn = signIn
        return .send(.signIn(.presented(.testConnectionButtonTapped)))
    }
}

public extension LockFeature.State {
    static func preview(authMode: AuthMode) -> Self {
        let serverURL = SampleServer.url
        return Self(
            account: AccountSummary(
                id: SessionCredentials.accountID(serverURL: serverURL, username: "alex"),
                username: "alex",
                serverURL: serverURL,
                isActive: true,
                authMode: authMode,
                requireSignIn: RequireSignIn(),
                isLocked: true
            )
        )
    }

    static func previewSeveralAccounts() -> Self {
        let state = preview(authMode: .local)
        @Shared(.inMemory(AccountSummary.sharedKey)) var accounts: [AccountSummary] = []
        var other = state.account
        other.id = "other"
        other.username = "sam"
        other.isLocked = false
        $accounts.withLock { $0 = [state.account, other] }
        return state
    }
}
