import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Localization
import NXTFoundation
import SwiftUI

extension APITokensFeature {
    static func fitsLimit(name: String) -> Bool {
        name.trimmed.utf16.count <= APITokenLimits.maxNameLength
    }

    static func lengthError(name: String) -> String? {
        fitsLimit(name: name) ? nil : L10n.ApiTokens.nameTooLong(APITokenLimits.maxNameLength)
    }

    static func isValid(name: String) -> Bool {
        !name.trimmed.isEmpty && fitsLimit(name: name)
    }

    func revoke(_ token: APIToken, state: inout State) -> Effect<Action> {
        state.lastChange = .revoke(token)
        state.isWorking = true
        state.errorMessage = nil
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            try await send(
                .revokeResponse(apiResult {
                    try await filesClient.revokeAPIToken(serverURL, token.id)
                    return token.id
                }),
                animation: DSMotion.listDiff
            )
        }
        .cancellable(id: CancelID.action, cancelInFlight: true)
    }

    func save(_ rename: Rename, state: inout State) -> Effect<Action> {
        state.lastChange = .rename(rename)
        state.isWorking = true
        state.errorMessage = nil
        let serverURL = state.serverURL
        let name = rename.name.trimmed
        let filesClient = filesClient
        return .run { send in
            try await send(.renameResponse(apiResult {
                try await filesClient.renameAPIToken(serverURL, rename.id, name)
            }))
        }
        .cancellable(id: CancelID.action, cancelInFlight: true)
    }
}
