import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import Localization

extension UserDetailFeature {
    func reduceTabs(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .tabChanged(tab):
            state.tab = tab
            if tab == .volumes, state.isUserVolumesEnabled == true, state.volumesPhase.shouldLoadOnAppear {
                return loadVolumes(&state)
            }
            return .none

        case .loadVolumes:
            return loadVolumes(&state)

        case let .volumesResponse(.success(volumes)):
            state.volumesPhase = .loaded
            state.volumes = IdentifiedArrayOf.firstWins(volumes)
            return .none

        case let .volumesResponse(.failure(error)):
            state.volumesPhase = .failed(error.userMessage)
            state.errorMessage = error.userMessage
            return .none

        default:
            return .none
        }
    }

    func reduceProfile(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .saveProfileTapped:
            guard state.isProfileSaveEnabled else { return .none }
            state.running.insert(.savingProfile)
            state.errorMessage = nil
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
            state.errorMessage = error.userMessage
            return .none

        default:
            return .none
        }
    }

    func loadVolumes(_ state: inout State) -> Effect<Action> {
        state.volumesPhase = .loading
        let serverURL = state.serverURL
        let id = state.user.id
        let filesClient = filesClient
        return .run { send in
            try await send(.volumesResponse(apiResult {
                try await filesClient.userVolumes(serverURL, id)
            }))
        }
        .cancellable(id: CancelID.volumes, cancelInFlight: true)
    }
}
