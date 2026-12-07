import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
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
            state.users = IdentifiedArray(users, id: \.id, uniquingIDsWith: { first, _ in first })
            if let user = state.detailUser {
                if !state.isProfileDirty {
                    seedProfileForm(&state, from: user)
                }
            } else if state.detailUserID != nil {
                state.detailUserID = nil
            }
            return .none

        case let .usersResponse(.failure(error)):
            state.phase = .failed(error.userMessage)
            return .none

        case let .featuresResponse(features):
            state.featuresPhase = .loaded
            state.isUserVolumesEnabled = features.isUserVolumesEnabled
            return .none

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
            return reduceSortSheetTappedAndSortSheetDismissed(&state, action)
        }
    }

    func reduceSortSheetTappedAndSortSheetDismissed(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .sortSheetTapped:
            state.sortSheet = .shown
            return .none

        case .sortSheetDismissed:
            state.sortSheet = .hidden
            return .none

        case let .userTapped(id):
            guard let user = state.users[id: id] else { return .none }
            state.detailUserID = id
            state.detailTab = .profile
            state.detailErrorMessage = nil
            state.volumes = []
            state.volumesPhase = .idle
            seedProfileForm(&state, from: user)
            var effects: [Effect<Action>] = []
            if !state.featuresPhase.hasLoaded {
                let serverURL = state.serverURL
                let filesClient = filesClient
                effects.append(.run { send in
                    if let features = try? await filesClient.serverFeatures(serverURL) {
                        await send(.featuresResponse(features))
                    }
                })
            }
            if state.isUserVolumesEnabled {
                effects.append(loadVolumes(&state, userID: id))
            }
            return .merge(effects)

        default:
            return reduceDetailDismissedAndDetailTabChanged(&state, action)
        }
    }

    func reduceDetailDismissedAndDetailTabChanged(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .detailDismissed:
            state.detailUserID = nil
            state.detailErrorMessage = nil
            state.isSavingProfile = false
            state.isUpdatingRoles = false
            state.userToGrantAdmin = nil
            state.securityResetToConfirm = nil
            state.isResettingSecurity = false
            state.volumeSheet?.isSubmitting = false
            if state.volumesPhase == .loading {
                state.volumesPhase = .idle
            }
            return .merge(
                [
                    .cancel(id: CancelID.saveProfile),
                    .cancel(id: CancelID.grantRole),
                    .cancel(id: CancelID.deleteUser),
                    .cancel(id: CancelID.securityReset),
                    .cancel(id: CancelID.volumeSave),
                    .cancel(id: CancelID.volumes),
                ] + state.volumes.map { .cancel(id: CancelID.volumeRemoval($0.id)) }
            )

        case let .detailTabChanged(tab):
            state.detailTab = tab
            if tab == .volumes, state.isUserVolumesEnabled, state.volumesPhase.shouldLoadOnAppear,
               let id = state.detailUserID
            {
                return loadVolumes(&state, userID: id)
            }
            return .none

        case let .volumesResponse(.success(volumes)):
            state.volumesPhase = .loaded
            state.volumes = IdentifiedArray(volumes, id: \.id, uniquingIDsWith: { first, _ in first })
            return .none

        default:
            return reduceVolumesResponseAndEditDisplayNameChanged(&state, action)
        }
    }

    func reduceVolumesResponseAndEditDisplayNameChanged(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .volumesResponse(.failure(error)):
            state.volumesPhase = .failed(error.userMessage)
            state.detailErrorMessage = error.userMessage
            return .none

        case let .editDisplayNameChanged(value):
            state.editDisplayName = value
            return .none

        case let .editUsernameChanged(value):
            state.editUsername = value
            return .none

        case let .editEmailChanged(value):
            state.editEmail = value
            return .none

        case .saveProfileTapped:
            guard let id = state.detailUserID, state.isProfileSaveEnabled else { return .none }
            state.isSavingProfile = true
            state.detailErrorMessage = nil
            let request = UpdateUserRequest(
                email: state.editEmail.trimmed,
                username: state.editUsername.trimmed,
                displayName: state.editDisplayName.trimmed
            )
            let serverURL = state.serverURL
            let filesClient = filesClient
            return .run { send in
                try await send(.profileResponse(apiResult {
                    try await filesClient.updateUser(serverURL, id, request)
                }))
            }
            .cancellable(id: CancelID.saveProfile, cancelInFlight: true)

        default:
            return reduceProfileResponse(&state, action)
        }
    }

    func reduceProfileResponse(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .profileResponse(.success(user)):
            state.isSavingProfile = false
            state.users[id: user.id] = user.withListFields(from: state.users[id: user.id])
            seedProfileForm(&state, from: user)
            state.toast = L10n.UserManagement.toastProfileUpdated
            return .none

        case let .profileResponse(.failure(error)):
            state.isSavingProfile = false
            state.detailErrorMessage = error.userMessage
            return .none

        case .grantAdminTapped:
            guard let user = state.detailUser, !user.isAdmin, !state.isUpdatingRoles else { return .none }
            state.userToGrantAdmin = user
            return .none

        case .grantAdminCancelled:
            state.userToGrantAdmin = nil
            return .none

        case .grantAdminConfirmed:
            guard let user = state.userToGrantAdmin else { return .none }
            state.userToGrantAdmin = nil
            guard !user.isAdmin, !state.isUpdatingRoles else { return .none }
            state.isUpdatingRoles = true
            state.detailErrorMessage = nil
            let request = UpdateUserRequest(roles: (Set(user.roles).union([UserRole.admin])).sorted())
            let serverURL = state.serverURL
            let filesClient = filesClient
            let id = user.id
            return .run { send in
                try await send(.rolesResponse(apiResult {
                    try await filesClient.updateUser(serverURL, id, request)
                }))
            }
            .cancellable(id: CancelID.grantRole, cancelInFlight: true)

        default:
            return reduceRolesResponse(&state, action)
        }
    }
}
