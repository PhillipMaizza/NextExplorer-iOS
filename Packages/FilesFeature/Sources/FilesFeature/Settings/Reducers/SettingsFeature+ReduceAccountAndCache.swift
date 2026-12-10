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
    func reduceCancelSignOutTappedAndConfirmSignOutTapped(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .cancelSignOutTapped:
            switch state.accountChange {
            case .confirmingSignOut: state.accountChange = .idle
            case .signOutFailed: state.accountChange = .failed
            case .idle, .signingOut, .leaving, .failed: break
            }
            return .none

        case .confirmSignOutTapped:
            guard state.accountChange == .confirmingSignOut || state.accountChange == .signOutFailed else {
                return .none
            }
            return .send(.delegate(.signOutButtonTapped))

        case let .switchAccountTapped(id):
            guard state.accounts.first(where: { $0.id == id })?.isActive != true else { return .none }
            guard !state.hasUnsavedAdminChanges else {
                state.accountPendingSwitch = id
                return .none
            }
            return .send(.delegate(.switchAccount(id)))

        case .switchDiscardingChangesConfirmed:
            guard let id = state.accountPendingSwitch else { return .none }
            state.accountPendingSwitch = nil
            return .send(.delegate(.switchAccount(id)))

        case .switchDiscardingChangesCancelled:
            state.accountPendingSwitch = nil
            return .none

        case let .addAccountTapped(serverURL):
            return .send(.delegate(.addAccountRequested(on: serverURL)))

        case let .removeAccountTapped(account):
            state.accountPendingRemoval = account
            return .none

        case .removeAccountCancelled:
            state.accountPendingRemoval = nil
            return .none

        default:
            return reduceRemoveAccountConfirmedAndRemoveAllDownloadsTapped(&state, action)
        }
    }

    func reduceRemoveAccountConfirmedAndRemoveAllDownloadsTapped(
        _ state: inout State,
        _ action: Action
    ) -> Effect<Action> {
        switch action {
        case .removeAccountConfirmed:
            guard let id = state.accountPendingRemoval?.id else { return .none }
            state.accountPendingRemoval = nil
            return .send(.delegate(.removeAccount(id)))

        case .removeAllDownloadsTapped:
            state.removeAllDownloadsPhase.ask()
            return .none

        case .removeAllDownloadsCancelled:
            state.removeAllDownloadsPhase.cancel()
            return .none

        case .removeAllDownloadsConfirmed:
            state.removeAllDownloadsPhase = .running
            let localDownloadStore = localDownloadStore
            let downloadScope = state.downloadScope
            return .run { send in
                let downloads = (try? localDownloadStore.list(downloadScope)) ?? []
                for download in downloads {
                    try? localDownloadStore.delete(download.url)
                }
                await send(.removeAllDownloadsResponse)
            }

        case .removeAllDownloadsResponse:
            state.removeAllDownloadsPhase = .idle
            state.hasDownloads = false
            state.downloadsSize = 0
            return .send(.delegate(.allDownloadsRemoved))

        case let .hasDownloadsResponse(hasDownloads):
            state.hasDownloads = hasDownloads
            return .none

        case let .downloadsSizeResponse(size):
            state.downloadsSize = size
            return .none

        default:
            return reduceCacheSizeResponseAndClearCacheTapped(&state, action)
        }
    }

    func reduceCacheSizeResponseAndClearCacheTapped(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .cacheSizeResponse(size):
            state.cacheSize = size
            return .none

        case .clearCacheTapped:
            state.clearCachePhase.ask()
            return .none

        case .clearCacheCancelled:
            state.clearCachePhase.cancel()
            return .none

        case .clearCacheConfirmed:
            state.clearCachePhase = .running
            let caches = RebuildableCaches.fromDependencies
            let scope = cacheScope.current()
            return .run { send in
                caches.clearAccount(scope)
                await send(.clearCacheResponse)
            }

        case .clearCacheResponse:
            state.clearCachePhase = .idle
            state.cacheSize = 0
            return .none

        case .delegate:
            return .none

        default:
            return .none
        }
    }

    func fetchPreferences(serverURL: URL) -> Effect<Action> {
        let filesClient = filesClient
        let cacheScope = cacheScope
        let askingScope = cacheScope.current()
        return .run { send in
            let result = try await apiResult { try await filesClient.fetchPreferences(serverURL) }
            guard cacheScope.current() == askingScope else { return }
            await send(.preferencesResponse(result))
        }
        .cancellable(id: CancelID.preferences, cancelInFlight: true)
    }
}
