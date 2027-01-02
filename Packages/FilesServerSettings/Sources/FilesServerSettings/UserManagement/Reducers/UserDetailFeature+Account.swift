import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Localization

extension UserDetailFeature {
    func reduceRoles(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .grantAdminButtonTapped:
            guard !state.user.isAdmin, !state.isUpdatingRoles else { return .none }
            state.confirmation = .grantAdmin(state.user)
            return .none

        case .grantAdminCancelled:
            guard state.confirmation?.grantAdmin != nil else { return .none }
            state.confirmation = nil
            return .none

        case .grantAdminConfirmed:
            guard let user = state.confirmation?.grantAdmin else { return .none }
            state.confirmation = nil
            guard !user.isAdmin, !state.isUpdatingRoles else { return .none }
            state.running.insert(.updatingRoles)
            state.failure = nil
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

        case let .rolesResponse(.success(user)):
            state.running.remove(.updatingRoles)
            state.user = user.withListFields(from: state.user)
            return .concatenate(
                .send(.delegate(.updated(state.user))),
                .send(.delegate(.toast(L10n.UserManagement.toastAdminGranted)))
            )

        case let .rolesResponse(.failure(error)):
            state.running.remove(.updatingRoles)
            state.failure = Failure(operation: .updatingRoles, message: error.userMessage)
            return .none

        default:
            return .none
        }
    }

    func reduceSecurity(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .securityResetButtonTapped(reset):
            state.confirmation = .securityReset(reset)
            return reset == .lock ? .send(.securityResetConfirmed) : .none

        case .securityResetCancelled:
            guard state.confirmation?.securityReset != nil else { return .none }
            state.confirmation = nil
            return .none

        case .securityResetConfirmed:
            guard let reset = state.confirmation?.securityReset else { return .none }
            state.confirmation = nil
            guard !state.isResettingSecurity else { return .none }
            state.running.insert(.resettingSecurity)
            state.failure = nil
            let serverURL = state.serverURL
            let filesClient = filesClient
            let id = state.user.id
            return .run { send in
                try await send(.securityResetResponse(id, reset, apiResult {
                    try await filesClient.resetUserSecurity(serverURL, id, reset)
                    return true
                }))
            }
            .cancellable(id: CancelID.securityReset, cancelInFlight: true)

        case let .securityResetResponse(_, reset, .success):
            state.running.remove(.resettingSecurity)
            state.user = state.user.afterReset(reset)
            return .concatenate(
                .send(.delegate(.updated(state.user))),
                .send(.delegate(.toast(reset.toast)))
            )

        case let .securityResetResponse(_, _, .failure(error)):
            state.running.remove(.resettingSecurity)
            state.failure = Failure(operation: .resettingSecurity, message: error.userMessage)
            return .none

        default:
            return .none
        }
    }

    func reduceDelete(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .deleteUserButtonTapped(user):
            guard !state.isRemovingUser else { return .none }
            state.confirmation = .delete(user)
            return .none

        case .deleteUserCancelled:
            guard state.confirmation?.delete != nil else { return .none }
            state.confirmation = nil
            return .none

        case .deleteUserConfirmed:
            guard let user = state.confirmation?.delete else { return .none }
            state.confirmation = nil
            state.running.insert(.removingUser)
            return .run { [serverURL = state.serverURL, filesClient] send in
                try await send(
                    .deleteUserResponse(user.id, apiResult {
                        try await filesClient.deleteUser(serverURL, user.id)
                        return true
                    }),
                    animation: DSMotion.listDiff
                )
            }
            .cancellable(id: CancelID.deleteUser(user.id), cancelInFlight: true)

        case let .deleteUserResponse(id, .success):
            state.running.remove(.removingUser)
            return .run { send in await send(.delegate(.deleted(id)), animation: DSMotion.listDiff) }

        case let .deleteUserResponse(id, .failure(error)):
            state.running.remove(.removingUser)
            state.failure = Failure(
                operation: .removingUser,
                message: error.userMessage,
                subject: state.otherUsers.first { $0.id == id }?.displayLabel
            )
            return .none

        case .setPasswordButtonTapped:
            return .send(.delegate(.setPasswordRequested(state.user)))

        default:
            return .none
        }
    }
}
