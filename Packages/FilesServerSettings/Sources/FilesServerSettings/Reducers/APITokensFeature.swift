import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import NXTFoundation
import SwiftUI

/// The signed in account's API tokens, mirroring the web client: a list, a form to make one, the
/// secret shown once, a rename and a revoke. Every route is reached with a session, never with a
/// token, and an installation without accounts answers 403 with a message.
@Reducer
public struct APITokensFeature {
    public enum Phase: Equatable, Sendable {
        case loading
        case failed(String)
        case loaded
    }

    /// How long a new token lasts. The server takes a number of days or none.
    enum Expiry: CaseIterable, Equatable, Sendable {
        case days30
        case days90
        case year
        case never

        var days: Int? {
            switch self {
            case .days30: 30
            case .days90: 90
            case .year: 365
            case .never: nil
            }
        }
    }

    struct CreateForm: Equatable, Sendable {
        var name = ""
        var scope: APIToken.Scope = .read
        var expiry: Expiry = .days90
        var password = ""
        var passwordError: String?
    }

    struct Rename: Equatable, Sendable {
        let id: String
        var name: String
    }

    @CasePathable
    @dynamicMemberLookup
    enum Dialog: Equatable {
        case create(CreateForm)
        case issued(IssuedAPIToken)
        case rename(Rename)
        case revoke(APIToken)
    }

    enum Change: Equatable {
        case rename(Rename)
        case revoke(APIToken)
    }

    @ObservableState
    public struct State: Equatable {
        let serverURL: URL
        /// Whether the account has a password to ask for. The server only checks one when it does.
        let isPasswordRequired: Bool
        public var phase: Phase = .loading
        var tokens: [APIToken] = []
        /// One request in flight at a time: the screen has a single action under way.
        public var isWorking = false
        var errorMessage: String?
        var dialog: Dialog?
        var lastChange: Change?
        var openTokenID: APIToken.ID?
        var openTokenName = ""

        public var changeFailure: String? {
            dialog?.create == nil && dialog?.rename == nil ? errorMessage : nil
        }

        var isGuideShown: Bool {
            switch phase {
            case .loading: false
            case .failed: true
            case .loaded: tokens.isEmpty
            }
        }

        var openToken: APIToken? {
            tokens.first { $0.id == openTokenID }
        }

        var now: Date {
            @Dependency(\.date.now) var now
            return now
        }

        var tokenSections: (usable: [APIToken], expired: [APIToken]) {
            let now = now
            return (tokens.filter { !$0.isExpired(now: now) }, tokens.filter { $0.isExpired(now: now) })
        }

        init(serverURL: URL, isPasswordRequired: Bool = true, phase: Phase = .loading, tokens: [APIToken] = []) {
            self.serverURL = serverURL
            self.isPasswordRequired = isPasswordRequired
            self.phase = phase
            self.tokens = tokens
        }

        public var hasReachedLimit: Bool {
            tokens.count >= APITokenLimits.maxTokensPerAccount
        }

        var isCreateEnabled: Bool {
            guard let form = dialog?.create, !isWorking else { return false }
            return APITokensFeature.isValid(name: form.name) && (!isPasswordRequired || !form.password.isEmpty)
        }

        var isCreateDirty: Bool {
            dialog?.create.map { $0 != CreateForm() } ?? false
        }

        var createNameError: String? {
            APITokensFeature.lengthError(name: createName)
        }

        var isOpenTokenNameUnsaved: Bool {
            guard let token = openToken else { return false }
            let name = openTokenName.trimmed
            return name != token.name && APITokensFeature.isValid(name: name)
        }

        var openTokenNameError: String? {
            APITokensFeature.lengthError(name: openTokenName)
        }
    }

    public enum Action: BindableAction, Equatable, Sendable {
        case binding(BindingAction<State>)
        case task
        case retryButtonTapped
        case listResponse(Result<[APIToken], FilesClientError>)
        case newTokenButtonTapped
        case createCancelled
        case createSubmitted
        case createResponse(Result<IssuedAPIToken, FilesClientError>)
        case issuedDismissed
        case tokenTapped(APIToken)
        case tokenClosed
        case tokenNameSaveButtonTapped
        case renameButtonTapped(APIToken)
        case renameCancelled
        case renameSubmitted
        case renameResponse(Result<APIToken, FilesClientError>)
        case revokeButtonTapped(APIToken)
        case revokeCancelled
        case revokeConfirmed
        case retryChangeButtonTapped
        case changeFailureDismissed
        case revokeResponse(Result<String, FilesClientError>)
    }

    @Dependency(\.filesClient) var filesClient

    enum CancelID {
        case load
        case action
    }

    init() {}

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding:
                return .none

            case .task, .retryButtonTapped:
                state.phase = .loading
                state.errorMessage = nil
                let serverURL = state.serverURL
                let filesClient = filesClient
                return .run { send in
                    try await send(.listResponse(apiResult { try await filesClient.fetchAPITokens(serverURL) }))
                }
                .cancellable(id: CancelID.load, cancelInFlight: true)

            case let .listResponse(.success(tokens)):
                state.tokens = tokens
                state.phase = .loaded
                return .none

            case let .listResponse(.failure(error)):
                state.phase = .failed(error.userMessage)
                return .none

            case .newTokenButtonTapped:
                guard state.phase == .loaded, !state.hasReachedLimit, !state.isWorking else { return .none }
                state.errorMessage = nil
                state.dialog = .create(CreateForm())
                return .none

            case .createCancelled:
                if state.dialog?.create != nil {
                    state.dialog = nil
                }
                state.errorMessage = nil
                guard !state.isWorking else { return .none }
                return .cancel(id: CancelID.action)

            case .createSubmitted:
                guard let form = state.dialog?.create, state.isCreateEnabled else { return .none }
                state.isWorking = true
                state.errorMessage = nil
                let serverURL = state.serverURL
                let name = form.name.trimmed
                let password = state.isPasswordRequired ? form.password : nil
                let filesClient = filesClient
                return .run { send in
                    try await send(
                        .createResponse(apiResult {
                            try await filesClient.createAPIToken(
                                serverURL,
                                name,
                                form.scope,
                                form.expiry.days,
                                password
                            )
                        }),
                        animation: DSMotion.listDiff
                    )
                }
                .cancellable(id: CancelID.action, cancelInFlight: true)

            case let .createResponse(.success(issued)):
                state.isWorking = false
                state.tokens.append(issued.token)
                guard state.dialog?.create != nil else { return .none }
                state.dialog = .issued(issued)
                return .none

            case let .createResponse(.failure(error)):
                state.isWorking = false
                guard state.dialog?.create != nil else { return .none }
                // A wrong password is typed again, so the field does not keep it.
                if case .serverMessage(401, _) = error {
                    state.editCreateForm {
                        $0.password = ""
                        $0.passwordError = error.userMessage
                    }
                } else {
                    state.errorMessage = error.userMessage
                }
                return .none

            case .issuedDismissed:
                if state.dialog?.issued != nil {
                    state.dialog = nil
                }
                return .none

            case let .tokenTapped(token):
                state.openTokenID = token.id
                state.openTokenName = token.name
                return .none

            case .tokenClosed:
                state.openTokenID = nil
                state.errorMessage = nil
                return .none

            case .tokenNameSaveButtonTapped:
                guard let token = state.openToken, state.isOpenTokenNameUnsaved, !state.isWorking else { return .none }
                return save(Rename(id: token.id, name: state.openTokenName.trimmed), state: &state)

            case let .renameButtonTapped(token):
                guard !state.isWorking else { return .none }
                state.errorMessage = nil
                state.dialog = .rename(Rename(id: token.id, name: token.name))
                return .none

            case .renameCancelled:
                state.closeRename()
                state.errorMessage = nil
                return .none

            case .renameSubmitted:
                guard let rename = state.dialog?.rename, state.isRenameEnabled else { return .none }
                return save(rename, state: &state)

            case let .renameResponse(.success(token)):
                state.isWorking = false
                state.closeRename()
                if let index = state.tokens.firstIndex(where: { $0.id == token.id }) {
                    state.tokens[index] = token
                }
                return .none

            case let .renameResponse(.failure(error)):
                state.isWorking = false
                state.closeRename()
                state.errorMessage = error.userMessage
                return .none

            case let .revokeButtonTapped(token):
                guard !state.isWorking else { return .none }
                state.errorMessage = nil
                state.dialog = .revoke(token)
                return .none

            case .revokeCancelled:
                if state.dialog?.revoke != nil {
                    state.dialog = nil
                }
                return .none

            case .revokeConfirmed:
                guard let token = state.dialog?.revoke, !state.isWorking else { return .none }
                state.dialog = nil
                return revoke(token, state: &state)

            case .changeFailureDismissed:
                state.errorMessage = nil
                return .none

            case .retryChangeButtonTapped:
                guard let change = state.lastChange, !state.isWorking else { return .none }
                switch change {
                case let .rename(rename): return save(rename, state: &state)
                case let .revoke(token): return revoke(token, state: &state)
                }

            case let .revokeResponse(.success(id)):
                state.isWorking = false
                state.tokens.removeAll { $0.id == id }
                state.openTokenID = nil
                return .none

            case let .revokeResponse(.failure(error)):
                state.isWorking = false
                state.errorMessage = error.userMessage
                return .none
            }
        }
    }
}
