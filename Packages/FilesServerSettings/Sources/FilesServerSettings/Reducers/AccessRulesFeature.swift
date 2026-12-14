import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import Foundation
import Localization

/// An admin editing the server's path scoped access rules via `PATCH /api/settings`. Mirrors
/// the web client's `SettingsAccessControl.vue`. The rule array is replaced wholesale on
/// save; the server normalises paths and drops empty ones, then echoes the result.
@Reducer
public struct AccessRulesFeature {
    @ObservableState
    public struct State: Equatable {
        public let serverURL: URL
        /// Last known from the server; the baseline `isDirty` compares against. `nil` until
        /// the first load succeeds.
        public var loaded: [AccessRule]?
        public var drafts: IdentifiedArrayOf<AccessRule> = []
        public var phase: SettingsFormPhase = .idle
        /// Save failures only; a load failure lives in `phase`.
        public var errorMessage: String?

        public init(serverURL: URL) {
            self.serverURL = serverURL
        }

        subscript(isRecursiveOf id: AccessRule.ID) -> Bool {
            get { drafts[id: id]?.isRecursive ?? false }
            set { drafts[id: id]?.isRecursive = newValue }
        }

        subscript(permissionOf id: AccessRule.ID) -> AccessRule.Permission {
            get { drafts[id: id]?.permission ?? .readWrite }
            set { drafts[id: id]?.permission = newValue }
        }

        public var isDirty: Bool {
            guard let loaded else { return false }
            return Array(drafts) != loaded
        }

        public var isSaveEnabled: Bool {
            isDirty && !isSaving && pathError == nil
        }

        var pathError: String? {
            drafts.first { !$0.isBlank && !$0.isPathAccepted }.map { L10n.AccessRules.errorPath($0.path) }
        }
    }

    public enum Action: BindableAction, Equatable, Sendable {
        case binding(BindingAction<State>)
        case onAppear
        case settingsResponse(Result<SystemSettings, FilesClientError>)
        case addRuleButtonTapped
        case removeRule(id: AccessRule.ID)
        case pathChanged(id: AccessRule.ID, String)
        case saveButtonTapped
        case saveResponse(Result<[AccessRule], FilesClientError>)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case saved
        }
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.uuid) var uuid

    private enum CancelID { case load, save }

    public init() {}

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding:
                return .none

            case .onAppear:
                guard !state.isSaving else { return .none }
                state.phase.beginReload()
                state.errorMessage = nil
                return .loadSettings(
                    filesClient,
                    serverURL: state.serverURL,
                    cancelID: CancelID.load,
                    response: { .settingsResponse($0) }
                )

            case .settingsResponse where state.isSaving:
                return .none

            case let .settingsResponse(.success(settings)):
                state.phase = .loaded
                // `access.rules` is admin only; an empty array from a non admin is
                // indistinguishable from an admin with no rules, so treat a response that
                // also lacks `thumbnails` as "not an admin".
                if settings.thumbnails == nil, settings.accessRules.isEmpty {
                    state.phase = .unavailable
                    return .none
                }
                if !state.isDirty {
                    state.loaded = settings.accessRules
                    state.drafts = IdentifiedArrayOf.firstWins(settings.accessRules)
                } else {
                    state.loaded = settings.accessRules
                }
                return .none

            case let .settingsResponse(.failure(error)):
                if state.loaded == nil {
                    state.phase.loadFailed(error.userMessage)
                } else {
                    state.errorMessage = error.userMessage
                }
                return .none

            case .addRuleButtonTapped:
                state.drafts.append(AccessRule(
                    id: uuid().uuidString,
                    path: "",
                    isRecursive: true,
                    permission: .readOnly
                ))
                state.errorMessage = nil
                return .none

            case let .removeRule(id):
                state.drafts.remove(id: id)
                state.errorMessage = nil
                return .none

            case let .pathChanged(id, value):
                state.drafts[id: id]?.path = value
                state.errorMessage = nil
                return .none

            case .saveButtonTapped:
                guard state.isSaveEnabled else { return .none }
                state.phase = .saving
                state.errorMessage = nil
                let serverURL = state.serverURL
                let rules = state.drafts.elements.filter { !$0.isBlank }
                let filesClient = filesClient
                return .run { send in
                    try await send(.saveResponse(apiResult {
                        try await filesClient.updateAccessRules(serverURL, rules)
                    }))
                }
                .cancellable(id: CancelID.save, cancelInFlight: true)
                .merge(with: .cancel(id: CancelID.load))

            case let .saveResponse(.success(rules)):
                state.phase = .loaded
                state.loaded = rules
                state.drafts = IdentifiedArrayOf.firstWins(rules)
                return .send(.delegate(.saved))

            case let .saveResponse(.failure(error)):
                state.phase = .loaded
                state.errorMessage = error.userMessage
                return .none

            case .delegate:
                return .none
            }
        }
    }
}

extension AccessRulesFeature.State: ServerSettingsFormState {
    public var hasLoaded: Bool {
        loaded != nil
    }
}
