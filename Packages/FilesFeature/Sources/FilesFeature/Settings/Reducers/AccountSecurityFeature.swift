import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import NetworkClient

@Reducer
public struct AccountSecurityFeature {
    @ObservableState
    public struct State: Equatable {
        var serverURL: URL
        var accountID: String
        var passwordStatus: SettingsFeature.PasswordStatus
        var localSignInStatus: SettingsFeature.LocalSignInStatus
        var clientCertificateStatus: ClientCertificateFeature.Status
        @Presents var changePassword: ChangePasswordFeature.State?
        @Presents var twoFactor: TwoFactorFeature.State?
        @Presents var apiTokens: APITokensFeature.State?
        @Presents var clientCertificate: ClientCertificateFeature.State?
        @Shared(.inMemory(AccountSummary.sharedKey)) var accounts: [AccountSummary] = []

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
        case twoFactorButtonTapped
        case twoFactor(PresentationAction<TwoFactorFeature.Action>)
        case apiTokensButtonTapped
        case apiTokens(PresentationAction<APITokensFeature.Action>)
        case apiTokensLeft
        case requireSignInChanged(RequireSignIn?)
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

        case .twoFactorButtonTapped:
            state.twoFactor = TwoFactorFeature.State(serverURL: state.serverURL)
            return .none

        case .apiTokensButtonTapped:
            state.apiTokens = APITokensFeature.State(
                serverURL: state.serverURL,
                isPasswordRequired: state.passwordStatus != .absent
            )
            return .none

        case .apiTokensLeft:
            state.apiTokens = nil
            return .none

        case let .requireSignInChanged(requireSignIn):
            let accountID = state.accountID
            state.$accounts.withLock { accounts in
                guard let index = accounts.firstIndex(where: { $0.id == accountID }) else { return }
                accounts[index].requireSignIn = requireSignIn
            }
            return .send(.delegate(.requireSignInChanged(accountID: accountID, requireSignIn)))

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
             .changePasswordButtonTapped, .twoFactorButtonTapped, .apiTokensButtonTapped,
             .apiTokensLeft, .requireSignInChanged:
            return .none
        }
    }
}

extension SettingsFeature.State {
    var securityContext: AccountSecurityFeature.State {
        get {
            AccountSecurityFeature.State(
                serverURL: serverURL,
                accountID: activeAccount.id,
                passwordStatus: passwordStatus,
                localSignInStatus: localSignInStatus,
                clientCertificateStatus: clientCertificateStatus,
                changePassword: changePassword,
                twoFactor: twoFactor,
                apiTokens: apiTokens,
                clientCertificate: clientCertificate
            )
        }
        set {
            passwordStatus = newValue.passwordStatus
            localSignInStatus = newValue.localSignInStatus
            clientCertificateStatus = newValue.clientCertificateStatus
            changePassword = newValue.changePassword
            twoFactor = newValue.twoFactor
            apiTokens = newValue.apiTokens
            clientCertificate = newValue.clientCertificate
        }
    }
}
