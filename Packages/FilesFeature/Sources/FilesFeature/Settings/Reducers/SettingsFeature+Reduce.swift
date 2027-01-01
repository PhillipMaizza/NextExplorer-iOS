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
    func reduceSettings(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .security(.delegate(.requireSignInChanged(accountID, requireSignIn))):
            return .send(.delegate(.requireSignInChanged(accountID: accountID, requireSignIn)))

        case .accountSettingsTapped:
            state.categoryPath = [.accounts]
            return .none

        case .account(.delegate(.signOut)):
            return .send(.delegate(.signOutButtonTapped))

        case let .account(.delegate(.switchRequested(id))):
            guard !state.hasUnsavedAdminChanges else {
                state.accountPendingSwitch = id
                return .none
            }
            return .send(.delegate(.switchAccount(id)))

        case let .account(.delegate(.switchAccount(id))):
            return .send(.delegate(.switchAccount(id)))

        case let .account(.delegate(.removeAccount(id))):
            return .send(.delegate(.removeAccount(id)))

        case let .account(.delegate(.addAccountRequested(serverURL))):
            return .send(.delegate(.addAccountRequested(on: serverURL)))

        case let .categoryPathChanged(path):
            state.categoryPath = path
            return .none

        default:
            return reduceChildDelegates(&state, action)
        }
    }
}
