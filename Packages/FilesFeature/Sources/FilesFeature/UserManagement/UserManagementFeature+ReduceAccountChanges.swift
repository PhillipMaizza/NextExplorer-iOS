import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Foundation
import Localization
import SwiftUI

extension UserManagementFeature {
    func reduceRolesResponse(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .rolesResponse(.success(user)):
            state.running.remove(.updatingRoles)
            state.users[id: user.id] = user.withListFields(from: state.users[id: user.id])
            state.toast = L10n.UserManagement.toastAdminGranted
            return .none

        case let .rolesResponse(.failure(error)):
            state.running.remove(.updatingRoles)
            state.detailErrorMessage = error.userMessage
            return .none

        case let .securityResetTapped(reset):
            state.securityResetToConfirm = reset
            return reset == .lock ? .send(.securityResetConfirmed) : .none

        case .securityResetCancelled:
            state.securityResetToConfirm = nil
            return .none

        case .securityResetConfirmed:
            let reset = state.securityResetToConfirm
            state.securityResetToConfirm = nil
            guard let reset, let id = state.detailUserID, !state.isResettingSecurity else { return .none }
            state.running.insert(.resettingSecurity)
            state.detailErrorMessage = nil
            let serverURL = state.serverURL
            let filesClient = filesClient
            return .run { send in
                try await send(.securityResetResponse(id, reset, apiResult {
                    try await filesClient.resetUserSecurity(serverURL, id, reset)
                    return true
                }))
            }
            .cancellable(id: CancelID.securityReset, cancelInFlight: true)

        default:
            return reduceSecurityResetResponse(&state, action)
        }
    }

    func reduceSecurityResetResponse(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .securityResetResponse(id, reset, .success):
            state.running.remove(.resettingSecurity)
            if let user = state.users[id: id] {
                state.users[id: id] = user.afterReset(reset)
            }
            state.toast = reset.toast
            return .none

        case let .securityResetResponse(_, _, .failure(error)):
            state.running.remove(.resettingSecurity)
            state.detailErrorMessage = error.userMessage
            return .none

        case let .deleteUserTapped(user):
            state.userToDelete = user
            return .none

        case .deleteUserCancelled:
            state.userToDelete = nil
            return .none

        case .deleteUserConfirmed:
            guard let user = state.userToDelete else { return .none }
            state.userToDelete = nil
            let serverURL = state.serverURL
            let filesClient = filesClient
            return .run { send in
                try await send(
                    .deleteUserResponse(user.id, apiResult {
                        try await filesClient.deleteUser(serverURL, user.id)
                        return true
                    }),
                    animation: DSMotion.listDiff
                )
            }
            .cancellable(id: CancelID.deleteUser, cancelInFlight: true)

        default:
            return reduceDeleteUserResponse(&state, action)
        }
    }

    func reduceDeleteUserResponse(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .deleteUserResponse(id, .success):
            state.users.remove(id: id)
            if state.detailUserID == id {
                state.detailUserID = nil
            }
            state.toast = L10n.UserManagement.toastUserRemoved
            return .none

        case let .deleteUserResponse(_, .failure(error)):
            state.detailErrorMessage = error.userMessage
            return .none

        case .createUserTapped:
            state.createSheet = CreateUserState(
                takenUsernames: Set(state.users.map { CredentialRules.usernameKey($0.username) }).subtracting([""]),
                passwordEmails: Set(
                    state.users.filter(\.hasLocalPassword)
                        .compactMap { $0.email.map(CredentialRules.emailKey) }
                )
            )
            return .none

        case .createSheetDismissed:
            state.createSheet = nil
            return .none

        case let .createEmailChanged(value):
            state.createSheet?.email = value
            return .none

        case let .createUsernameChanged(value):
            state.createSheet?.username = value
            return .none

        case let .createPasswordChanged(value):
            state.createSheet?.password = value
            return .none

        case let .createIsAdminChanged(value):
            state.createSheet?.isAdmin = value
            return .none

        default:
            return reduceCreateSubmitTappedAndCreateResponse(&state, action)
        }
    }

    func reduceCreateSubmitTappedAndCreateResponse(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .createSubmitTapped:
            guard let sheet = state.createSheet, sheet.isSubmitEnabled else { return .none }
            state.createSheet?.isSubmitting = true
            state.createSheet?.errorMessage = nil
            let request = CreateUserRequest(
                email: sheet.email.trimmed,
                username: sheet.username.trimmed.isEmpty ? nil : sheet.username.trimmed,
                password: sheet.password,
                isAdmin: sheet.isAdmin
            )
            let serverURL = state.serverURL
            let filesClient = filesClient
            return .run { send in
                try await send(
                    .createResponse(apiResult {
                        try await filesClient.createUser(serverURL, request)
                    }),
                    animation: DSMotion.listDiff
                )
            }
            .cancellable(id: CancelID.createUser, cancelInFlight: true)

        case let .createResponse(.success(user)):
            state.createSheet = nil
            state.users.append(user)
            state.toast = L10n.UserManagement.toastUserCreated
            #if os(macOS)
                return .merge(reloadUsers(&state), .send(.userTapped(user.id)))
            #else
                return reloadUsers(&state)
            #endif

        case let .createResponse(.failure(error)):
            state.createSheet?.isSubmitting = false
            state.createSheet?.errorMessage = error.userMessage
            return .none

        default:
            return reduceSetPasswordTappedAndPasswordSheetDismissed(&state, action)
        }
    }

    func reduceSetPasswordTappedAndPasswordSheetDismissed(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .setPasswordTapped:
            guard let user = state.detailUser else { return .none }
            state.passwordSheet = PasswordSheetState(
                userID: user.id,
                userLabel: user.displayLabel,
                hasExistingPassword: user.hasLocalPassword
            )
            return .none

        case .passwordSheetDismissed:
            state.passwordSheet = nil
            return .none

        case let .passwordFieldChanged(value):
            state.passwordSheet?.password = value
            return .none

        case .passwordSubmitTapped:
            guard let sheet = state.passwordSheet, sheet.isSubmitEnabled else { return .none }
            state.passwordSheet?.isSubmitting = true
            state.passwordSheet?.errorMessage = nil
            let serverURL = state.serverURL
            let filesClient = filesClient
            let userID = sheet.userID
            let password = sheet.password
            return .run { send in
                try await send(.passwordResponse(apiResult {
                    try await filesClient.setUserPassword(serverURL, userID, password)
                    return true
                }))
            }
            .cancellable(id: CancelID.setPassword, cancelInFlight: true)

        case .passwordResponse(.success):
            state.passwordSheet = nil
            state.toast = L10n.UserManagement.toastPasswordUpdated
            return reloadUsers(&state)

        default:
            return reducePasswordResponseAndAddVolumeTapped(&state, action)
        }
    }
}
