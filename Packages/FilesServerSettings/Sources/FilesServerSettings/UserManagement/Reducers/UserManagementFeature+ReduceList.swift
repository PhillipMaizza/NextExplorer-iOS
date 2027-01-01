import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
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
            if let id = state.detailUserID {
                guard let user = state.users[id: id] else {
                    state.detailVisibility = .hidden
                    return .none
                }
                return .send(.detail(.presented(.listAnswered(user, otherUsers: state.otherUsers(than: id)))))
            }
            return .none

        case let .usersResponse(.failure(error)):
            state.phase = .failed(error.userMessage)
            return .none

        case let .featuresResponse(features):
            state.isUserVolumesEnabled = features.isUserVolumesEnabled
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

        default:
            return reduceDetail(&state, action)
        }
    }

    func reduceDetail(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .userButtonTapped(id):
            guard id == state.detailUserID || !state.hasUnsavedProfile else {
                state.leaving = .asking(.user(id))
                return .none
            }
            return openDetail(&state, id: id)

        case .detailDismissed:
            state.leaving = nil
            state.detail = nil
            return .none

        case .detail(.presented(.tabChanged(.volumes))):
            guard state.isUserVolumesEnabled == true, state.detail?.volumes.phase.shouldLoadOnAppear == true else {
                return .none
            }
            return .send(.detail(.presented(.volumes(.load))))

        case let .detail(.presented(.delegate(delegate))):
            return reduceDetailDelegate(&state, delegate)

        case .detail(.presented(.profileResponse(.failure))):
            state.leaving = nil
            return .none

        case .detail:
            return .none

        default:
            return reduceLeaving(&state, action)
        }
    }

    private func reduceLeaving(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .detailBackButtonTapped:
            guard !state.hasUnsavedProfile else {
                state.leaving = .asking(.list)
                return .none
            }
            return .send(.detailDismissed)

        case .leaveCancelled:
            state.leaving = nil
            return .none

        case .leaveDiscardConfirmed:
            guard case let .asking(target) = state.leaving else { return .none }
            return leave(&state, to: target)

        case .leaveSaveConfirmed:
            guard case let .asking(target) = state.leaving,
                  state.detail?.isProfileSaveEnabled == true else { return .none }
            state.leaving = .saving(target)
            return .send(.detail(.presented(.saveProfileButtonTapped)))

        default:
            return reduceSheets(&state, action)
        }
    }

    private func leave(_ state: inout State, to target: LeaveTarget) -> Effect<Action> {
        state.leaving = nil
        switch target {
        case .list: return .send(.detailDismissed)
        case let .user(id): return openDetail(&state, id: id)
        }
    }

    func openDetail(_ state: inout State, id: User.ID) -> Effect<Action> {
        guard let user = state.users[id: id] else { return .none }
        state.detailVisibility = .shown
        var effects: [Effect<Action>] = []
        let otherUsers = state.otherUsers(than: id)
        let isOwnAccount = id == state.currentUserID
        if let open = state.detail?.user.id {
            let opened: UserDetailFeature.Action = open == id
                ? .reopened
                : .switchedTo(user, otherUsers: otherUsers, isOwnAccount: isOwnAccount)
            effects.append(.send(.detail(.presented(opened))))
        } else {
            state.detail = UserDetailFeature.State(
                serverURL: state.serverURL,
                user: user,
                otherUsers: otherUsers,
                isOwnAccount: isOwnAccount
            )
        }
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
    }

    func reduceDetailDelegate(_ state: inout State, _ delegate: UserDetailFeature.Action.Delegate) -> Effect<Action> {
        switch delegate {
        case let .updated(user):
            state.users[id: user.id] = user
            return .none

        case let .deleted(id):
            state.users.remove(id: id)
            state.toast = DSToastNotice(L10n.UserManagement.toastUserRemoved, after: state.toast)
            guard let open = state.detail?.user else { return .none }
            if open.id == id {
                state.leaving = nil
                state.detail = nil
                return .none
            }
            return .send(.detail(.presented(.listAnswered(open, otherUsers: state.otherUsers(than: open.id)))))

        case let .toast(message):
            state.toast = DSToastNotice(message, after: state.toast)
            guard case let .saving(target) = state.leaving, state.detail?.isSavingProfile == false else { return .none }
            return leave(&state, to: target)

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
