import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import Localization
import NXTFoundation

extension UserDetailFeature {
    func reduceTabs(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .tabChanged(tab):
            state.tab = tab
            return .none

        case .reopened:
            state.tab = .profile
            state.failure = nil
            state.volumes.volumes = []
            state.volumes.phase = .idle
            state.seedProfileForm()
            return .none

        case let .switchedTo(user, otherUsers, isOwnAccount):
            state.running = []
            state.user = user
            state.otherUsers = otherUsers
            state.isOwnAccount = isOwnAccount
            state.tab = .profile
            state.failure = nil
            state.volumes.userID = user.id
            state.volumes.volumes = []
            state.volumes.phase = .idle
            state.seedProfileForm()
            return .merge(
                .cancel(id: CancelID.saveProfile),
                .cancel(id: CancelID.grantRole),
                .cancel(id: CancelID.securityReset),
                .cancel(id: UserVolumesFeature.CancelID.load)
            )

        case let .listAnswered(user, otherUsers):
            guard user.id == state.user.id else { return .none }
            state.user = user
            state.otherUsers = otherUsers
            if !state.isProfileDirty {
                state.seedProfileForm()
            }
            return .none

        default:
            return .none
        }
    }

    func reduceProfile(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .saveProfileButtonTapped:
            guard state.isProfileSaveEnabled else { return .none }
            state.running.insert(.savingProfile)
            state.failure = nil
            let request = UpdateUserRequest(
                email: state.editEmail.trimmed,
                username: state.editUsername.trimmed,
                displayName: state.editDisplayName.trimmed
            )
            let serverURL = state.serverURL
            let id = state.user.id
            let filesClient = filesClient
            return .run { send in
                try await send(.profileResponse(apiResult {
                    try await filesClient.updateUser(serverURL, id, request)
                }))
            }
            .cancellable(id: CancelID.saveProfile, cancelInFlight: true)

        case .discardProfileButtonTapped:
            state.failure = nil
            state.seedProfileForm()
            return .none

        case let .profileResponse(.success(user)):
            state.running.remove(.savingProfile)
            state.user = user.withListFields(from: state.user)
            state.seedProfileForm(from: user)
            return .concatenate(
                .send(.delegate(.updated(state.user))),
                .send(.delegate(.toast(L10n.UserManagement.toastProfileUpdated)))
            )

        case let .profileResponse(.failure(error)):
            state.running.remove(.savingProfile)
            state.failure = Failure(operation: .savingProfile, message: error.userMessage)
            return .none

        default:
            return .none
        }
    }

    func reduceFailure(_ state: inout State, _ action: Action) -> Effect<Action> {
        if action == .failureDismissed {
            state.failure = nil
        }
        return .none
    }

    func reduceVolumesDelegate(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .volumes(.delegate(.toast(message))):
            return .send(.delegate(.toast(message)))

        case let .volumes(.delegate(.failed(message))):
            state.failure = Failure(operation: .removingVolume, message: message)
            return .none

        default:
            return .none
        }
    }
}
