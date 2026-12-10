import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Foundation
import Localization
import NetworkClient
import ShareUploads

extension SettingsFeature {
    func loadSignInStatus(serverURL: URL) -> Effect<Action> {
        let filesClient = filesClient
        return .merge(
            .run { send in
                try await send(
                    .authMethodsResponse(apiResult { try await filesClient.fetchAuthMethods(serverURL) }),
                    animation: DSMotion.listDiff
                )
            }
            .cancellable(id: CancelID.authMethods, cancelInFlight: true),
            .run { send in
                try await send(
                    .authStatusResponse(apiResult { try await filesClient.fetchAuthStatus(serverURL) }),
                    animation: DSMotion.listDiff
                )
            }
            .cancellable(id: CancelID.authStatus, cancelInFlight: true)
        )
    }
}
