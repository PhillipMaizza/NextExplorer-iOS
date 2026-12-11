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
    func startupChecks() -> Effect<Action> {
        .merge(
            .send(.storage(.appeared)),
            .send(.offline(.appeared)),
            .send(.security(.appeared)),
            .send(.uploadDefaults(.onAppear))
        )
    }

    func reduceOnAppear(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .onAppear:
            let checks = startupChecks()
            guard state.preferencesPhase != .loading else { return checks }
            state.preferencesPhase = .loading
            return .merge(
                .send(.security(.statusReloadRequested)),
                checks,
                .send(.serverInfo(.appeared)),
                .send(.preferences(.loadPreferences))
            )

        default:
            return .none
        }
    }
}
