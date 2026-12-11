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
    func startupChecks(_ state: State) -> Effect<Action> {
        let loadUploadDefaults = Effect<Action>.send(.uploadDefaults(.onAppear))
        return .merge(
            LocalStorageFeature().load(state.storageContext).map(Action.storage),
            OfflineSettingsFeature().load().map(Action.offline),
            AccountSecurityFeature().lookUpCertificate(state.securityContext).map(Action.security),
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
                AccountSecurityFeature().loadSignInStatus(serverURL: serverURL).map(Action.security),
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
