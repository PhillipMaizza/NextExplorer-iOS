import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Localization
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
        var createForm: CreateForm?
        var issued: IssuedAPIToken?
        var rename: Rename?
        var tokenPendingRevoke: APIToken?
        var openTokenID: APIToken.ID?
        var openTokenName = ""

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
            guard let form = createForm, !isWorking else { return false }
            return APITokensFeature.isValid(name: form.name) && (!isPasswordRequired || !form.password.isEmpty)
        }

        var isCreateDirty: Bool {
            createForm.map { $0 != CreateForm() } ?? false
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

        var createName: String {
            get { createForm?.name ?? "" }
            set { createForm?.name = newValue }
        }

        var createScope: APIToken.Scope {
            get { createForm?.scope ?? .read }
            set { createForm?.scope = newValue }
        }

        var createExpiry: Expiry {
            get { createForm?.expiry ?? .days90 }
            set { createForm?.expiry = newValue }
        }

        var createPassword: String {
            get { createForm?.password ?? "" }
            set {
                createForm?.password = newValue
                createForm?.passwordError = nil
            }
        }

        var renameName: String {
            get { rename?.name ?? "" }
            set { rename?.name = newValue }
        }

        var isRenameEnabled: Bool {
            guard let rename, !isWorking else { return false }
            return APITokensFeature.isValid(name: rename.name)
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
        case revokeResponse(Result<String, FilesClientError>)
    }

    @Dependency(\.filesClient) var filesClient

    private enum CancelID {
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
                state.createForm = CreateForm()
                return .none

            case .createCancelled:
                state.createForm = nil
                state.errorMessage = nil
                guard !state.isWorking else { return .none }
                return .cancel(id: CancelID.action)

            case .createSubmitted:
                guard let form = state.createForm, state.isCreateEnabled else { return .none }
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
                guard state.createForm != nil else { return .none }
                state.createForm = nil
                state.issued = issued
                return .none

            case let .createResponse(.failure(error)):
                state.isWorking = false
                guard state.createForm != nil else { return .none }
                // A wrong password is typed again, so the field does not keep it.
                if case .serverMessage(401, _) = error {
                    state.createForm?.password = ""
                    state.createForm?.passwordError = error.userMessage
                } else {
                    state.errorMessage = error.userMessage
                }
                return .none

            case .issuedDismissed:
                state.issued = nil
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
                state.rename = Rename(id: token.id, name: token.name)
                return .none

            case .renameCancelled:
                state.rename = nil
                state.errorMessage = nil
                return .none

            case .renameSubmitted:
                guard let rename = state.rename, state.isRenameEnabled else { return .none }
                return save(rename, state: &state)

            case let .renameResponse(.success(token)):
                state.isWorking = false
                state.rename = nil
                if let index = state.tokens.firstIndex(where: { $0.id == token.id }) {
                    state.tokens[index] = token
                }
                return .none

            case let .renameResponse(.failure(error)):
                state.isWorking = false
                state.rename = nil
                state.errorMessage = error.userMessage
                return .none

            case let .revokeButtonTapped(token):
                guard !state.isWorking else { return .none }
                state.errorMessage = nil
                state.tokenPendingRevoke = token
                return .none

            case .revokeCancelled:
                state.tokenPendingRevoke = nil
                return .none

            case .revokeConfirmed:
                guard let token = state.tokenPendingRevoke, !state.isWorking else { return .none }
                state.tokenPendingRevoke = nil
                state.isWorking = true
                state.errorMessage = nil
                let serverURL = state.serverURL
                let filesClient = filesClient
                return .run { send in
                    try await send(
                        .revokeResponse(apiResult {
                            try await filesClient.revokeAPIToken(serverURL, token.id)
                            return token.id
                        }),
                        animation: DSMotion.listDiff
                    )
                }
                .cancellable(id: CancelID.action, cancelInFlight: true)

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

extension APITokensFeature {
    static func fitsLimit(name: String) -> Bool {
        name.trimmed.utf16.count <= APITokenLimits.maxNameLength
    }

    static func lengthError(name: String) -> String? {
        fitsLimit(name: name) ? nil : L10n.ApiTokens.nameTooLong(APITokenLimits.maxNameLength)
    }

    static func isValid(name: String) -> Bool {
        !name.trimmed.isEmpty && fitsLimit(name: name)
    }

    private func save(_ rename: Rename, state: inout State) -> Effect<Action> {
        state.isWorking = true
        state.errorMessage = nil
        let serverURL = state.serverURL
        let name = rename.name.trimmed
        let filesClient = filesClient
        return .run { send in
            try await send(.renameResponse(apiResult {
                try await filesClient.renameAPIToken(serverURL, rename.id, name)
            }))
        }
        .cancellable(id: CancelID.action, cancelInFlight: true)
    }
}
