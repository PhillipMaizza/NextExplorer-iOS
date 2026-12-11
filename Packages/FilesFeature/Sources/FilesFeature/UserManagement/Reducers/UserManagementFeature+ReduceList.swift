import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Localization
import SwiftUI

extension UserManagementFeature {
    func reduceUsers(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .onAppear:
            guard state.users.isEmpty else { return .none }
            return loadEverything(&state)

        case .refreshRequested:
            return loadEverything(&state)

        case let .usersResponse(.success(users)):
            state.phase = .loaded
            state.users = IdentifiedArrayOf.firstWins(users)
            if let id = state.detail?.user.id {
                guard let user = state.users[id: id] else {
                    state.detail = nil
                    return .none
                }
                let others = state.otherUsers(than: id)
                state.detail?.adopt(user, otherUsers: others)
            }
            return .none

        case let .usersResponse(.failure(error)):
            state.phase = .failed(error.userMessage)
            return .none

        case let .featuresResponse(features):
            state.isUserVolumesEnabled = features.isUserVolumesEnabled
            state.detail?.isUserVolumesEnabled = features.isUserVolumesEnabled
            return .none

        case .toastDismissed:
            state.toast = nil
            return .none

        default:
            return reduceSort(&state, action)
        }
    }

    func reduceSort(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .searchQueryChanged(query):
            state.searchQuery = query
            return .none

        case let .sortOptionChanged(option):
            state.sortOption = option
            return .none

        case let .sortDirectionChanged(direction):
            state.sortDirection = direction
            return .none

        case .sortSheetTapped:
            state.sortSheet = .shown
            return .none

        case .sortSheetDismissed:
            state.sortSheet = .hidden
            return .none

        default:
            return reduceDetail(&state, action)
        }
    }

    func reduceDetail(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .userTapped(id):
            guard let user = state.users[id: id] else { return .none }
            if state.detail?.user.id == id {
                state.detail?.reopen()
            } else {
                state.detail = UserDetailFeature.State(
                    serverURL: state.serverURL,
                    user: user,
                    otherUsers: state.otherUsers(than: id),
                    isOwnAccount: id == state.currentUserID,
                    isUserVolumesEnabled: state.isUserVolumesEnabled
                )
            }
            var effects: [Effect<Action>] = []
            if state.isUserVolumesEnabled == nil {
                let serverURL = state.serverURL
                let filesClient = filesClient
                effects.append(.run { send in
                    if let features = try? await filesClient.serverFeatures(serverURL) {
                        await send(.featuresResponse(features))
                    }
                })
            }
            if state.isUserVolumesEnabled == true {
                effects.append(.send(.detail(.presented(.volumes(.load)))))
            }
            return .merge(effects)

        case .detailDismissed:
            state.detail = nil
            return .none

        case let .detail(.presented(.delegate(delegate))):
            return reduceDetailDelegate(&state, delegate)

        case .detail:
            return .none

        default:
            return reduceSheets(&state, action)
        }
    }

    func reduceDetailDelegate(_ state: inout State, _ delegate: UserDetailFeature.Action.Delegate) -> Effect<Action> {
        switch delegate {
        case let .updated(user):
            state.users[id: user.id] = user
            return .none

        case let .deleted(id):
            state.users.remove(id: id)
            if state.detail?.user.id == id {
                state.detail = nil
            } else if let open = state.detail?.user.id {
                let others = state.otherUsers(than: open)
                state.detail?.otherUsers = others
            }
            state.toast = L10n.UserManagement.toastUserRemoved
            return .none

        case let .toast(message):
            state.toast = message
            return .none

        case let .setPasswordRequested(user):
            state.passwordSheet = PasswordSheetState(
                userID: user.id,
                userLabel: user.displayLabel,
                hasExistingPassword: user.hasLocalPassword
            )
            return .none
        }
    }
}

extension UserManagementFeature.State {
    func otherUsers(than id: User.ID) -> [User] {
        users.filter { $0.id != id }
    }
}
