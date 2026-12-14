import ComposableArchitecture
import Foundation

@Reducer
struct UploadFolderRouting {
    typealias State = AppFeature.State
    typealias Action = AppFeature.Action

    var body: some Reducer<State, Action> {
        Reduce(update)
    }

    private func update(into state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case let .uploadNotificationButtonTapped(tap):
            state.pendingUploadFolder = AppFeature.PendingUploadFolder(tap: tap)
            return openPendingFolder(&state)

        case .destination(.authenticated(.mainTab(.delegate(.started)))):
            return openPendingFolder(&state)

        default:
            return .none
        }
    }

    private func openPendingFolder(_ state: inout State) -> Effect<Action> {
        guard let pending = state.pendingUploadFolder, let current = state.currentAccountID else { return .none }
        if current == pending.tap.accountID {
            state.pendingUploadFolder = nil
            return .send(.destination(.authenticated(.mainTab(.goToFolderRequested(pending.tap.folder)))))
        }
        guard !pending.hasRequestedSwitch, state.accounts.contains(where: { $0.id == pending.tap.accountID }) else {
            state.pendingUploadFolder = nil
            return .none
        }
        state.pendingUploadFolder?.hasRequestedSwitch = true
        return .send(.destination(.authenticated(.mainTab(.delegate(.switchAccount(pending.tap.accountID))))))
    }
}
