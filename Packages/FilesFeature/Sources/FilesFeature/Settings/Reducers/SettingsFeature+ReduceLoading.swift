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
        let localDownloadStore = localDownloadStore
        let previewCacheStore = previewCacheStore
        let downloadScope = state.downloadScope
        let checkDownloads = Effect<Action>.run { send in
            let downloads = (try? localDownloadStore.list(downloadScope)) ?? []
            await send(.hasDownloadsResponse(!downloads.isEmpty))
            await send(.downloadsSizeResponse(downloads.reduce(0) { $0 + $1.size }))
        }
        let directoryCacheStore = directoryCacheStore
        let jsonCacheStore = jsonCacheStore
        let localThumbnailStore = localThumbnailStore
        let sizeScope = cacheScope.current()
        let checkCacheSize = Effect<Action>.run { send in
            await send(.cacheSizeResponse(Self.cacheSizeBytes(
                scope: sizeScope, preview: previewCacheStore, directories: directoryCacheStore,
                lists: jsonCacheStore,
                uploadThumbnails: localThumbnailStore
            )))
        }
        let offlineFileStore = offlineFileStore
        let checkOfflineSize = Effect<Action>.run { send in
            await send(.offlineSizeResponse(offlineFileStore.totalSizeBytes()))
        }
        let loadUploadDefaults = Effect<Action>.send(.uploadDefaults(.onAppear))
        return .merge(
            checkDownloads,
            checkCacheSize,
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
