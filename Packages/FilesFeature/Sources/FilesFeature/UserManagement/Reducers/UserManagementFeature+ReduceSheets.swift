import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Localization
import SwiftUI

extension UserManagementFeature {
    func reduceSheets(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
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

        default:
            return reduceCreateSubmit(&state, action)
        }
    }

    func reduceCreateSubmit(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .createSubmitTapped:
            guard let sheet = state.createSheet, sheet.isSubmitEnabled else { return .none }
            state.createSheet?.isSubmitting = true
            state.createSheet?.errorMessage = nil
            let request = sheet.request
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
            if let id = state.detail?.user.id {
                let others = state.otherUsers(than: id)
                state.detail?.otherUsers = others
            }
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
            return reducePasswordSheet(&state, action)
        }
    }

    func reducePasswordSheet(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .passwordSheetDismissed:
            state.passwordSheet = nil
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

        case let .passwordResponse(.failure(error)):
            state.passwordSheet?.isSubmitting = false
            state.passwordSheet?.errorMessage = error.userMessage
            return .none

        default:
            return .none
        }
    }
}
