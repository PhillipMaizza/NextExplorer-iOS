import ComposableArchitecture
import CoreModels
import FolderPickerFeature
import Foundation
import Localization

@Reducer
public struct AccessRuleEditorFeature {
    enum Phase: Equatable {
        case editing
        case confirmingRemoval
        case saving
        case failed(String)
    }

    @ObservableState
    public struct State: Equatable {
        let serverURL: URL
        let original: AccessRule?
        var rule: AccessRule
        var phase = Phase.editing
        @Presents var folderPicker: DestinationPickerFeature.State?

        init(serverURL: URL, editing rule: AccessRule) {
            self.serverURL = serverURL
            original = rule
            self.rule = rule
        }

        init(serverURL: URL, newRuleID: AccessRule.ID) {
            self.serverURL = serverURL
            original = nil
            rule = AccessRule(id: newRuleID, path: "", isRecursive: true, permission: .readOnly)
        }

        var isNew: Bool {
            original == nil
        }

        var isDirty: Bool {
            rule != original ?? Self(serverURL: serverURL, newRuleID: rule.id).rule
        }

        var isSaving: Bool {
            phase == .saving
        }

        var isSaveEnabled: Bool {
            rule.isPathAccepted && rule != original && !isSaving
        }

        var failureMessage: String? {
            guard case let .failed(message) = phase else { return nil }
            return message
        }
    }

    public enum Action: Equatable, Sendable {
        case folderButtonTapped
        case folderPicker(PresentationAction<DestinationPickerFeature.Action>)
        case permissionSelected(AccessRule.Permission)
        case recursiveChanged(Bool)
        case saveButtonTapped
        case removeButtonTapped
        case removeConfirmed
        case removeCancelled
        case saveFailed(String)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case save(AccessRule)
            case remove(AccessRule.ID)
        }
    }

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .folderButtonTapped:
                guard !state.isSaving else { return .none }
                state.folderPicker = DestinationPickerFeature.State(
                    serverURL: state.serverURL,
                    accessRuleStartingAt: (state.rule.path as NSString).deletingLastPathComponent
                )
                return .none

            case let .folderPicker(.presented(.delegate(.confirmed(path)))):
                state.folderPicker = nil
                state.rule.path = path
                state.phase = .editing
                return .none

            case .folderPicker(.presented(.delegate(.cancelled))):
                state.folderPicker = nil
                return .none

            case .folderPicker:
                return .none

            case let .permissionSelected(permission):
                state.rule.permission = permission
                state.phase = .editing
                return .none

            case let .recursiveChanged(isRecursive):
                state.rule.isRecursive = isRecursive
                state.phase = .editing
                return .none

            case .saveButtonTapped:
                guard state.isSaveEnabled else { return .none }
                state.phase = .saving
                return .send(.delegate(.save(state.rule)))

            case .removeButtonTapped:
                guard !state.isNew, !state.isSaving else { return .none }
                state.phase = .confirmingRemoval
                return .none

            case .removeCancelled:
                guard state.phase == .confirmingRemoval else { return .none }
                state.phase = .editing
                return .none

            case .removeConfirmed:
                guard state.phase == .confirmingRemoval else { return .none }
                state.phase = .saving
                return .send(.delegate(.remove(state.rule.id)))

            case let .saveFailed(message):
                state.phase = .failed(message)
                return .none

            case .delegate:
                return .none
            }
        }
        .ifLet(\.$folderPicker, action: \.folderPicker) {
            DestinationPickerFeature()
        }
    }
}
