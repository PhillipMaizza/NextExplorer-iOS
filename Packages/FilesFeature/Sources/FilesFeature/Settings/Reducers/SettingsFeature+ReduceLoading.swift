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
    func reduceServerFeaturesResponseAndVolumesResponse(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .serverFeaturesResponse(features):
            state.features = features
            guard features.isVolumeUsageEnabled else { return .none }
            let serverURL = state.serverURL
            let filesClient = filesClient
            return .run { send in
                guard let volumes = try? await filesClient.volumes(serverURL) else { return }
                await send(.volumesResponse(volumes))
            }
            .cancellable(id: CancelID.serverUsage, cancelInFlight: true)

        case let .volumesResponse(volumes):
            state.serverUsage = IdentifiedArrayOf.firstWins(volumes.map { VolumeUsage(volume: $0, usage: nil) })
            let serverURL = state.serverURL
            let filesClient = filesClient
            return .merge(volumes.map { volume in
                .run { send in
                    try await send(.serverUsageResponse(
                        path: volume.path,
                        apiResult { try await filesClient.fetchUsage(serverURL, volume.path) }
                    ))
                }
            })
            .cancellable(id: CancelID.volumeUsage, cancelInFlight: false)

        case let .serverUsageResponse(path, .success(usage)):
            state.serverUsage[id: path]?.usage = usage
            return .none

        case .serverUsageResponse(_, .failure):
            return .none

        default:
            return reduceOnAppear(&state, action)
        }
    }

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
            let filesClient = filesClient
            return .merge(
                loadSignInStatus(serverURL: serverURL),
                checks,
                .run { send in
                    try await send(.brandingResponse(apiResult { try await filesClient.fetchBranding(serverURL) }))
                },
                .run { send in
                    guard let features = try? await filesClient.serverFeatures(serverURL) else { return }
                    await send(.serverFeaturesResponse(features))
                },
                fetchPreferences(serverURL: serverURL)
            )

        default:
            return reduceLoadPreferencesAndLaunchFolderClearTapped(&state, action)
        }
    }

    func reduceLoadPreferencesAndLaunchFolderClearTapped(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .loadPreferences:
            return fetchPreferences(serverURL: state.serverURL)

        case .launchFolderClearTapped:
            return saveLaunchFolder(&state, nil)

        case .launchFolderChooseTapped:
            state.launchFolderPicker = DestinationPickerFeature.State(
                serverURL: state.serverURL,
                launchFolderStartingAt: state.launchFolder.map { ($0 as NSString).deletingLastPathComponent } ?? ""
            )
            return .none

        case let .launchFolderPicker(.presented(.delegate(.confirmed(path)))):
            state.launchFolderPicker = nil
            return saveLaunchFolder(&state, path)

        case .launchFolderPicker(.presented(.delegate(.cancelled))):
            state.launchFolderPicker = nil
            return .none

        case .launchFolderPicker:
            return .none

        case let .preferencesResponse(.success(preferences)):
            state.preferencesPhase = .loaded
            state.$preferences.withLock { $0.adopt(preferences) }
            return .none

        case let .preferencesResponse(.failure(error)):
            state.preferencesPhase = .failed(error.userMessage)
            return .none

        case let .showHiddenFilesToggled(value):
            return .syncPreference(.showHiddenFiles, value, in: state.$preferences, serverURL: state.serverURL)

        case let .setShowThumbnails(value):
            return .syncPreference(.showThumbnails, value, in: state.$preferences, serverURL: state.serverURL)

        case .signOutButtonTapped:
            guard state.accountChange == .idle || state.accountChange == .failed else { return .none }
            state.accountChange = .confirmingSignOut
            return .none

        default:
            return reduceCancelSignOutTappedAndConfirmSignOutTapped(&state, action)
        }
    }
}
