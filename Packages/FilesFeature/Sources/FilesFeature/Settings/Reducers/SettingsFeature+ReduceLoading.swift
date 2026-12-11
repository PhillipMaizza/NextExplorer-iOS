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
    func clientCertificateLookup(_ state: State) -> Effect<Action> {
        let clientCertificateClient = clientCertificateClient
        let certificateOrigin = ClientCertificateOrigin(url: state.serverURL)
        return .run { send in
            guard let certificateOrigin else { return }
            await send(.clientCertificateStatusLoaded(clientCertificateClient.summary(certificateOrigin)))
        }
    }

    func startupChecks(_ state: State) -> Effect<Action> {
        let offlineFileStore = offlineFileStore
        let checkOfflineSize = Effect<Action>.run { send in
            await send(.offlineSizeResponse(offlineFileStore.totalSizeBytes()))
        }
        let loadUploadDefaults = Effect<Action>.send(.uploadDefaults(.onAppear))
        return .merge(
            LocalStorageFeature().load(state.storageContext).map(Action.storage),
            checkOfflineSize,
            clientCertificateLookup(state),
            loadUploadDefaults
        )
    }

    func reduceOnAppear(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .onAppear:
            let checks = startupChecks(state)
            guard state.preferencesPhase != .loading else { return checks }
            state.preferencesPhase = .loading
            let serverURL = state.serverURL
            return .merge(
                loadSignInStatus(serverURL: serverURL),
                checks,
                ServerInfoFeature().load(state.serverInfoContext).map(Action.serverInfo),
                FilePreferencesFeature().fetchPreferences(serverURL: serverURL).map(Action.preferences)
            )

        default:
            return reduceSignOutTapped(&state, action)
        }
    }

    func reduceSignOutTapped(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .signOutButtonTapped:
            guard state.accountChange == .idle || state.accountChange == .failed else { return .none }
            state.accountChange = .confirmingSignOut
            return .none

        default:
            return reduceCancelSignOutTappedAndConfirmSignOutTapped(&state, action)
        }
    }
}
