import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Localization
import NetworkClient

@Reducer
public struct AccountSecurityFeature {
    @ObservableState
    public struct State: Equatable {
        var serverURL: URL
        var accountID: String
        public var passwordStatus = PasswordStatus.unknown
        var localSignInStatus = LocalSignInStatus.unknown
        var clientCertificateStatus = ClientCertificateFeature.Status.loading
        public var passwordToast: DSToastNotice?
        @Presents public var changePassword: ChangePasswordFeature.State?
        @Presents public var twoFactor: TwoFactorFeature.State?
        @Presents public var apiTokens: APITokensFeature.State?
        @Presents public var clientCertificate: ClientCertificateFeature.State?
        @Shared(.inMemory(AccountSummary.sharedKey)) var accounts: [AccountSummary] = []

        public init(
            serverURL: URL,
            accountID: String,
            passwordStatus: PasswordStatus = .unknown,
            localSignInStatus: LocalSignInStatus = .unknown,
            clientCertificateStatus: ClientCertificateFeature.Status = .loading
        ) {
            self.serverURL = serverURL
            self.accountID = accountID
            self.passwordStatus = passwordStatus
            self.localSignInStatus = localSignInStatus
            self.clientCertificateStatus = clientCertificateStatus
        }

        var requireSignIn: RequireSignIn? {
            accounts.first { $0.id == accountID }?.requireSignIn
        }

        public var shouldShowPasswordRow: Bool {
            localSignInStatus == .enabled || localSignInStatus == .unconfirmed
        }

        public var shouldShowTwoFactorRow: Bool {
            shouldShowPasswordRow && (passwordStatus == .present || passwordStatus == .unconfirmed)
        }

        private var isSignedInWithPassword: Bool {
            accounts.first { $0.id == accountID }?.authMode != .oidc
        }

        public var isPasswordRowLoading: Bool {
            isSignedInWithPassword && localSignInStatus == .unknown
        }

        public var isTwoFactorRowLoading: Bool {
            isSignedInWithPassword
                && (localSignInStatus == .unknown || (shouldShowPasswordRow && passwordStatus == .unknown))
        }

        public var clientCertificateName: String? {
            guard case let .installed(summary) = clientCertificateStatus else { return nil }
            return summary.subject
        }

        public var clientCertificateDetail: String {
            @Dependency(\.date.now) var now
            return clientCertificateStatus.settingsDetail(now: now)
        }

        var isSignInStatusSettled: Bool {
            [.present, .absent].contains(passwordStatus) && [.enabled, .disabled].contains(localSignInStatus)
        }
    }

    public enum Action: Equatable, Sendable {
        case appeared
        case statusReloadRequested
        case signInStatusRequested
        case authMethodsResponse(Result<[SignInMethod], FilesClientError>)
        case authStatusResponse(Result<AuthStatus, FilesClientError>)
        case changePasswordButtonTapped
        case changePassword(PresentationAction<ChangePasswordFeature.Action>)
        case passwordToastDismissed
        case twoFactorButtonTapped
        case twoFactor(PresentationAction<TwoFactorFeature.Action>)
        case apiTokensButtonTapped
        case apiTokens(PresentationAction<APITokensFeature.Action>)
        case requireSignInToggled(Bool)
        case lockAfterChanged(RequireSignIn.LockAfter)
        case shouldKeepOfflineFilesChanged(Bool)
        case clientCertificateButtonTapped
        case clientCertificateStatusLoaded(ClientCertificateSummary?)
        case clientCertificate(PresentationAction<ClientCertificateFeature.Action>)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case requireSignInChanged(accountID: String, RequireSignIn?)
        }
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.clientCertificateClient) var clientCertificateClient

    enum CancelID: Hashable { case authMethods, authStatus }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce(reduceSecurity)
            .ifLet(\.$changePassword, action: \.changePassword) {
                ChangePasswordFeature()
            }
            .ifLet(\.$twoFactor, action: \.twoFactor) {
                TwoFactorFeature()
            }
            .ifLet(\.$apiTokens, action: \.apiTokens) {
                APITokensFeature()
            }
            .ifLet(\.$clientCertificate, action: \.clientCertificate) {
                ClientCertificateFeature()
            }
    }

    private func loadSignInStatus(serverURL: URL) -> Effect<Action> {
        let filesClient = filesClient
        return .merge(
            .run { send in
                try await send(
                    .authMethodsResponse(apiResult { try await filesClient.fetchAuthMethods(serverURL) }),
                    animation: DSMotion.listDiff
                )
            }
            .cancellable(id: CancelID.authMethods, cancelInFlight: true),
            .run { send in
                try await send(
                    .authStatusResponse(apiResult { try await filesClient.fetchAuthStatus(serverURL) }),
                    animation: DSMotion.listDiff
                )
            }
            .cancellable(id: CancelID.authStatus, cancelInFlight: true)
        )
    }

    private func lookUpCertificate(_ state: State) -> Effect<Action> {
        let clientCertificateClient = clientCertificateClient
        let certificateOrigin = ClientCertificateOrigin(url: state.serverURL)
        return .run { send in
            guard let certificateOrigin else { return }
            await send(.clientCertificateStatusLoaded(clientCertificateClient.summary(certificateOrigin)))
        }
    }

    private func setRequireSignIn(_ state: inout State, _ requireSignIn: RequireSignIn?) -> Effect<Action> {
        let accountID = state.accountID
        state.$accounts.withLock { accounts in
            guard let index = accounts.firstIndex(where: { $0.id == accountID }) else { return }
            accounts[index].requireSignIn = requireSignIn
        }
        return .send(.delegate(.requireSignInChanged(accountID: accountID, requireSignIn)))
    }

    func reduceSecurity(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .appeared:
            return lookUpCertificate(state)

        case .statusReloadRequested:
            return loadSignInStatus(serverURL: state.serverURL)

        case .signInStatusRequested:
            guard !state.isSignInStatusSettled else { return .none }
            return loadSignInStatus(serverURL: state.serverURL)

        case .changePasswordButtonTapped:
            state.changePassword = ChangePasswordFeature.State(
                serverURL: state.serverURL,
                mode: state.passwordStatus == .absent ? .add : .change
            )
            return .none

        case .changePassword(.presented(.delegate(.passwordAdded))):
            state.passwordStatus = .present
            state.changePassword = nil
            return .none

        case .changePassword(.presented(.delegate(.passwordChanged))):
            guard Device.isPhone else { return .none }
            state.changePassword = nil
            state.passwordToast = DSToastNotice(L10n.UserManagement.toastPasswordUpdated, after: state.passwordToast)
            return .none

        case .passwordToastDismissed:
            state.passwordToast = nil
            return .none

        case .twoFactorButtonTapped:
            state.twoFactor = TwoFactorFeature.State(serverURL: state.serverURL)
            return .none

        case .apiTokensButtonTapped:
            state.apiTokens = APITokensFeature.State(
                serverURL: state.serverURL,
                isPasswordRequired: state.passwordStatus != .absent
            )
            return .none

        default:
            return reduceRequireSignIn(&state, action)
        }
    }

    func reduceRequireSignIn(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .requireSignInToggled(isOn):
            return setRequireSignIn(&state, isOn ? RequireSignIn() : nil)

        case let .lockAfterChanged(lockAfter):
            guard var updated = state.requireSignIn else { return .none }
            updated.lockAfter = lockAfter
            return setRequireSignIn(&state, updated)

        case let .shouldKeepOfflineFilesChanged(shouldKeep):
            guard var updated = state.requireSignIn else { return .none }
            updated.shouldKeepOfflineFiles = shouldKeep
            return setRequireSignIn(&state, updated)

        default:
            return reduceSignInStatus(&state, action)
        }
    }

    func reduceSignInStatus(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .authMethodsResponse(.success(methods)):
            state.passwordStatus = methods.hasPassword ? .present : .absent
            return .none

        case .authMethodsResponse(.failure):
            if state.passwordStatus == .unknown {
                state.passwordStatus = .unconfirmed
            }
            return .none

        case let .authStatusResponse(.success(status)):
            state.localSignInStatus = status.isLocalEnabled ? .enabled : .disabled
            return .none

        case .authStatusResponse(.failure):
            if state.localSignInStatus == .unknown {
                state.localSignInStatus = .unconfirmed
            }
            return .none

        default:
            return reduceClientCertificate(&state, action)
        }
    }

    func reduceClientCertificate(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .clientCertificateButtonTapped:
            guard let origin = ClientCertificateOrigin(url: state.serverURL) else { return .none }
            state.clientCertificate = ClientCertificateFeature.State(
                origin: origin,
                status: state.clientCertificateStatus
            )
            return .none

        case let .clientCertificateStatusLoaded(summary):
            state.clientCertificateStatus = summary.map(ClientCertificateFeature.Status.installed) ?? .empty
            return .none

        case let .clientCertificate(.presented(.delegate(.installed(summary)))):
            state.clientCertificateStatus = .installed(summary)
            return .none

        case .clientCertificate(.presented(.delegate(.removed))):
            state.clientCertificateStatus = .empty
            return .none

        case .changePassword, .twoFactor, .apiTokens, .clientCertificate, .delegate,
             .signInStatusRequested, .appeared, .statusReloadRequested, .authMethodsResponse, .authStatusResponse,
             .changePasswordButtonTapped, .passwordToastDismissed, .twoFactorButtonTapped, .apiTokensButtonTapped,
             .requireSignInToggled, .lockAfterChanged, .shouldKeepOfflineFilesChanged:
            return .none
        }
    }
}
