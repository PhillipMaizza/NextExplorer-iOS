import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Localization
import NetworkClient
import ShareUploads

extension SettingsFeature {
    func reduceCancelSignOutTappedAndConfirmSignOutTapped(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .cancelSignOutTapped:
            switch state.accountChange {
            case .confirmingSignOut: state.accountChange = .idle
            case .signOutFailed: state.accountChange = .failed
            case .idle, .signingOut, .leaving, .failed: break
            }
            return .none

        case .confirmSignOutTapped:
            guard state.accountChange == .confirmingSignOut || state.accountChange == .signOutFailed else {
                return .none
            }
            return .send(.delegate(.signOutButtonTapped))

        case let .switchAccountTapped(id):
            guard state.accounts.first(where: { $0.id == id })?.isActive != true else { return .none }
            guard !state.hasUnsavedAdminChanges else {
                state.accountPendingSwitch = id
                return .none
            }
            return .send(.delegate(.switchAccount(id)))

        case .switchDiscardingChangesConfirmed:
            guard let id = state.accountPendingSwitch else { return .none }
            state.accountPendingSwitch = nil
            return .send(.delegate(.switchAccount(id)))

        case .switchDiscardingChangesCancelled:
            state.accountPendingSwitch = nil
            return .none

        case let .addAccountTapped(serverURL):
            return .send(.delegate(.addAccountRequested(on: serverURL)))

        case let .removeAccountTapped(account):
            state.accountPendingRemoval = account
            return .none

        case .removeAccountCancelled:
            state.accountPendingRemoval = nil
            return .none

        default:
            return reduceRemoveAccountConfirmed(&state, action)
        }
    }

    func reduceRemoveAccountConfirmed(
        _ state: inout State,
        _ action: Action
    ) -> Effect<Action> {
        switch action {
        case .removeAccountConfirmed:
            guard let id = state.accountPendingRemoval?.id else { return .none }
            state.accountPendingRemoval = nil
            return .send(.delegate(.removeAccount(id)))

        default:
            return .none
        }
    }
}
