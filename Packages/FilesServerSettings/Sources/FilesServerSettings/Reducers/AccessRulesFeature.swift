import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import FolderPickerFeature
import Foundation
import Localization

/// An admin editing the server's path scoped access rules via `PATCH /api/settings`. Mirrors
/// the web client's `SettingsAccessControl.vue`. The rule array is replaced wholesale on
/// save; the server normalises paths and drops empty ones, then echoes the result.
@Reducer
public struct AccessRulesFeature {
    @ObservableState
    public struct State: Equatable {
        let serverURL: URL
        /// Last known from the server; the baseline `isDirty` compares against. `nil` until
        /// the first load succeeds.
        var loaded: IdentifiedArrayOf<AccessRule>?
        var drafts: IdentifiedArrayOf<AccessRule> = []
        public var phase: SettingsFormPhase = .idle
        /// Save failures only; a load failure lives in `phase`.
        public var errorMessage: String?
        @Presents var editor: AccessRuleEditorFeature.State?
        @Presents var folderPicker: DestinationPickerFeature.State?
        var ruleChoosingFolder: AccessRule.ID?

        init(serverURL: URL) {
            self.serverURL = serverURL
        }

        subscript(isRecursiveOf id: AccessRule.ID) -> Bool {
            get { drafts[id: id]?.isRecursive ?? false }
            set { drafts[id: id]?.isRecursive = newValue }
        }

        subscript(pathOf id: AccessRule.ID) -> String {
            get { drafts[id: id]?.path ?? "" }
            set {
                drafts[id: id]?.path = newValue
                errorMessage = nil
            }
        }

        subscript(permissionOf id: AccessRule.ID) -> AccessRule.Permission {
            get { drafts[id: id]?.permission ?? .readWrite }
            set { drafts[id: id]?.permission = newValue }
        }

        public var isDirty: Bool {
            guard let loaded else { return false }
            return drafts != loaded
        }

        public var showsEmptyGuide: Bool {
            loaded != nil && drafts.isEmpty && !isUnavailable && phase.errorMessage == nil
        }

        public var canAddRule: Bool {
            loaded != nil && !isSaving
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
        case saveButtonTapped
        case discardButtonTapped
        case saveResponse(Result<[AccessRule], FilesClientError>)
        case ruleTapped(AccessRule.ID)
        case newRuleButtonTapped
        case folderButtonTapped(AccessRule.ID)
        case folderPicker(PresentationAction<DestinationPickerFeature.Action>)
        case editor(PresentationAction<AccessRuleEditorFeature.Action>)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case saved
        }
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.uuid) var uuid

    private enum CancelID { case load, save }

    init() {}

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
                let rules = Self.withUniqueIDs(settings.accessRules)
                if !state.isDirty {
                    state.drafts = rules
                    state.loaded = rules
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
                guard state.canAddRule else { return .none }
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

            case .discardButtonTapped:
                state.drafts = state.loaded ?? []
                state.errorMessage = nil
                return .none

            case .saveButtonTapped:
                guard state.isSaveEnabled else { return .none }
                return save(state.drafts, in: &state)

            case let .ruleTapped(id):
                guard !state.isSaving, let rule = state.drafts[id: id] else { return .none }
                state.editor = AccessRuleEditorFeature.State(serverURL: state.serverURL, editing: rule)
                return .none

            case .newRuleButtonTapped:
                guard !state.isSaving, state.loaded != nil else { return .none }
                state.editor = AccessRuleEditorFeature.State(serverURL: state.serverURL, newRuleID: uuid().uuidString)
                return .none

            case let .folderButtonTapped(id):
                guard !state.isSaving, let rule = state.drafts[id: id] else { return .none }
                state.ruleChoosingFolder = id
                state.folderPicker = DestinationPickerFeature.State(
                    serverURL: state.serverURL,
                    accessRuleStartingAt: (rule.path as NSString).deletingLastPathComponent
                )
                return .none

            case let .folderPicker(.presented(.delegate(.confirmed(path)))):
                if let id = state.ruleChoosingFolder {
                    state[pathOf: id] = path
                }
                state.folderPicker = nil
                return .none

            case .folderPicker(.presented(.delegate(.cancelled))):
                state.folderPicker = nil
                return .none

            case .folderPicker:
                return .none

            case let .editor(.presented(.delegate(.save(rule)))):
                var rules = state.drafts
                rules.updateOrAppend(rule)
                return save(rules, in: &state)

            case let .editor(.presented(.delegate(.remove(id)))):
                var rules = state.drafts
                rules.remove(id: id)
                return save(rules, in: &state)

            case .editor:
                return .none

            case let .saveResponse(.success(rules)):
                state.phase = .loaded
                let rules = Self.withUniqueIDs(rules)
                state.loaded = rules
                state.drafts = rules
                state.editor = nil
                return .send(.delegate(.saved))

            case let .saveResponse(.failure(error)):
                state.phase = .loaded
                if state.editor != nil {
                    return .send(.editor(.presented(.saveFailed(error.userMessage))))
                }
                state.errorMessage = error.userMessage
                return .none

            case .delegate:
                return .none
            }
        }
        .ifLet(\.$editor, action: \.editor) {
            AccessRuleEditorFeature()
        }
        .ifLet(\.$folderPicker, action: \.folderPicker) {
            DestinationPickerFeature()
        }
    }

    private static func withUniqueIDs(_ rules: [AccessRule]) -> IdentifiedArrayOf<AccessRule> {
        rules.reduce(into: []) { unique, rule in
            var rule = rule
            while unique[id: rule.id] != nil {
                rule.id += "-copy"
            }
            unique.append(rule)
        }
    }

    private static func applying(
        _ drafts: [AccessRule], since loaded: [AccessRule], to current: [AccessRule]
    ) -> [AccessRule] {
        let added = current.filter { rule in !loaded.contains { $0.isSame(as: rule) } }
        var rules = current
        for original in loaded {
            let draft = drafts.first { $0.id == original.id }
            let untouched = rules.firstIndex { $0.isSame(as: original) }
            if let draft, !draft.isSame(as: original) {
                rules.put(draft, at: untouched ?? rules.firstIndex { $0.path == original.path })
            } else if draft == nil, let untouched {
                rules.remove(at: untouched)
            }
        }
        for draft in drafts where !loaded.contains(where: { $0.id == draft.id }) {
            rules.put(draft, at: rules.firstIndex { rule in
                rule.path == draft.path && added.contains { $0.isSame(as: rule) }
            })
        }
        return rules
    }

    private func save(_ rules: IdentifiedArrayOf<AccessRule>, in state: inout State) -> Effect<Action> {
        state.phase = .saving
        state.errorMessage = nil
        let serverURL = state.serverURL
        let filledRules = rules.elements.filter { !$0.isBlank }
        let loaded = state.loaded?.elements ?? []
        let filesClient = filesClient
        return .run { send in
            try await send(.saveResponse(apiResult {
                let current = try await filesClient.fetchSystemSettings(serverURL).accessRules
                return try await filesClient.updateAccessRules(
                    serverURL, Self.applying(filledRules, since: loaded, to: current)
                )
            }))
        }
        .cancellable(id: CancelID.save, cancelInFlight: true)
        .merge(with: .cancel(id: CancelID.load))
    }
}

private extension [AccessRule] {
    mutating func put(_ rule: AccessRule, at index: Int?) {
        if let index {
            self[index] = rule
        } else {
            append(rule)
        }
    }
}

private extension AccessRule {
    func isSame(as other: AccessRule) -> Bool {
        path == other.path && isRecursive == other.isRecursive && permission == other.permission
    }
}

extension AccessRulesFeature.State: ServerSettingsFormState {
    public var hasLoaded: Bool {
        loaded != nil
    }
}
