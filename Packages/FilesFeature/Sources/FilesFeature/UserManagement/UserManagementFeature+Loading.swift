import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Foundation
import Localization
import SwiftUI

extension UserManagementFeature {
    func loadEverything(_ state: inout State) -> Effect<Action> {
        let serverURL = state.serverURL
        let filesClient = filesClient
        if state.users.isEmpty {
            state.phase = .loading
        }
        return .run { send in
            try await send(.usersResponse(apiResult {
                try await filesClient.listUsers(serverURL)
            }))
            if let features = try? await filesClient.serverFeatures(serverURL) {
                await send(.featuresResponse(features))
            }
        }
        .cancellable(id: CancelID.load, cancelInFlight: true)
    }

    func reloadUsers(_ state: inout State) -> Effect<Action> {
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            try await send(.usersResponse(apiResult {
                try await filesClient.listUsers(serverURL)
            }))
        }
        .cancellable(id: CancelID.reload, cancelInFlight: true)
    }

    func loadVolumes(_ state: inout State, userID: String) -> Effect<Action> {
        state.volumesPhase = .loading
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            try await send(.volumesResponse(apiResult {
                try await filesClient.userVolumes(serverURL, userID)
            }))
        }
        .cancellable(id: CancelID.volumes, cancelInFlight: true)
    }

    func seedProfileForm(_ state: inout State, from user: User) {
        state.editDisplayName = user.displayName ?? ""
        state.editUsername = user.username
        state.editEmail = user.email ?? ""
    }
}
