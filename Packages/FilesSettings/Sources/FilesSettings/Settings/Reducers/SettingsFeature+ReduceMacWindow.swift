import ComposableArchitecture
import Foundation

extension SettingsFeature.State {
    var visibleMacCategory: SettingsCategory {
        user.isAdmin || !SettingsCategory.admin.contains(macCategory) ? macCategory : .appearance
    }

    func hasUnsavedChanges(inCategory category: SettingsCategory) -> Bool {
        category.adminPane.map(hasUnsavedChanges(in:)) ?? false
    }
}

extension SettingsFeature {
    func reduceMacWindow(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .macCategorySelected(category):
            guard category != state.visibleMacCategory else { return .none }
            guard !state.hasUnsavedChanges(inCategory: state.visibleMacCategory) else {
                state.pendingSelection = category
                return .none
            }
            return show(category, in: &state)

        case let .categoryLeft(category):
            return release(category, in: state)

        case .selectionDiscardConfirmed:
            guard let category = state.pendingSelection else { return .none }
            state.pendingSelection = nil
            return show(category, in: &state)

        case .selectionDiscardCancelled:
            state.pendingSelection = nil
            return .none

        case .discardPromptRequested:
            state.prompt = .discardChanges
            return .none

        case .licensesButtonTapped:
            state.prompt = .licenses
            return .none

        case let .promptDismissed(prompt):
            if state.prompt == prompt {
                state.prompt = nil
            }
            return .none

        case .macWindowAppeared:
            state.windowOwnerAccountID = state.accountID
            return open(state.visibleMacCategory, in: state)

        case .macWindowDisappeared:
            guard state.accountID == state.windowOwnerAccountID,
                  !state.hasUnsavedChanges(inCategory: state.visibleMacCategory) else { return .none }
            return release(state.visibleMacCategory, in: state)

        default:
            return .none
        }
    }

    private func show(_ category: SettingsCategory, in state: inout State) -> Effect<Action> {
        state.$macCategory.withLock { $0 = category }
        return open(category, in: state)
    }

    func open(_ category: SettingsCategory, in state: State) -> Effect<Action> {
        if let pane = category.adminPane {
            state.admin.isOpen(pane) ? .none : .send(.admin(.paneOpened(pane)))
        } else if category == .apiTokens, state.security.apiTokens == nil {
            .send(.security(.apiTokensButtonTapped))
        } else {
            .none
        }
    }

    private func release(_ category: SettingsCategory, in state: State) -> Effect<Action> {
        if let pane = category.adminPane {
            .send(.admin(.paneLeft(pane)))
        } else if category == .apiTokens, state.security.apiTokens != nil {
            .send(.security(.apiTokens(.dismiss)))
        } else {
            .none
        }
    }
}
