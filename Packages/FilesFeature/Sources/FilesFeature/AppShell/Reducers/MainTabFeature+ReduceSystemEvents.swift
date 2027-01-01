import ComposableArchitecture
import CoreModels
import Foundation
import Localization
import NetworkClient
import ShareUploads

extension MainTabFeature {
    func reduceAppBecameActive(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .sceneBecameActive:
            let now = date.now
            guard let last = state.lastActiveSync else {
                state.lastActiveSync = now
                return .none
            }
            #if os(macOS)
                if now.timeIntervalSince(last) < Self.macActiveSyncInterval {
                    return .none
                }
            #endif
            state.lastActiveSync = now
            return .send(.appBecameActive)

        case .appBecameActive:
            return .merge(
                .send(.browse(.pathStackRefreshRequested)),
                .send(.sharedBrowse(.pathStackRefreshRequested)),
                .send(.favorites(.stack(.refreshAllRequested))),
                .send(.uploads(.appResumed)),
                .send(.settings(.preferences(.loadPreferences))),
                queueDeferredShares(state),
                .send(.offline(.autoSync(force: false)))
            )

        default:
            return reduceObserveConnectivity(&state, action)
        }
    }

    func reduceObserveConnectivity(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .task:
            let sharedFiles = Self.drainSharedFileInbox(&state)
            state.$offlineProgress.withLock { $0 = OfflineDownloadProgress() }
            let connectivity = connectivity
            let clientCertificateClient = clientCertificateClient
            let certificateOrigin = ClientCertificateOrigin(url: state.browse.root.serverURL)
            return .merge(
                sharedFiles,
                .send(.settings(.preferences(.loadPreferences))),
                .send(.offline(.autoSync(force: false))),
                queueDeferredShares(state),
                .run { _ in
                    if let certificateOrigin {
                        _ = await clientCertificateClient.summary(certificateOrigin)
                    }
                },
                .run { send in
                    var isPreviouslyOnline = true
                    for await online in connectivity.events() {
                        defer { isPreviouslyOnline = online }
                        if online, !isPreviouslyOnline {
                            await send(.connectivityRestored)
                        }
                    }
                }
                .cancellable(id: CancelID.connectivity, cancelInFlight: true)
            )

        default:
            return reduceConnectivityRestoredAndBrowse(&state, action)
        }
    }

    static func drainSharedFileInbox(_ state: inout State) -> Effect<Action> {
        let urls = state.sharedFileInbox
        guard !urls.isEmpty else { return .none }
        state.$sharedFileInbox.withLock { $0 = [] }
        state.selectedTab = .browse
        return .send(.browse(.receiveSharedFiles(urls)))
    }

    func reduceConnectivityRestoredAndBrowse(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .connectivityRestored:
            return .merge(
                .send(.browse(.pathStackRefreshRequested)),
                .send(.sharedBrowse(.pathStackRefreshRequested)),
                .send(.favorites(.refreshButtonTapped)),
                .send(.favorites(.stack(.refreshAllRequested))),
                .send(.shared(.refreshRequested)),
                .send(.offline(.autoSync(force: true))),
                Self.refreshTrashIfLoaded(state)
            )

        case .browse(.delegate(.favoritesChanged)),
             .sharedBrowse(.delegate(.favoritesChanged)),
             .favorites(.delegate(.favoritesChanged)),
             .downloads(.delegate(.favoritesChanged)):
            return .send(.favorites(.refreshButtonTapped))

        case .browse(.delegate(.openDownloadsTapped)),
             .sharedBrowse(.delegate(.openDownloadsTapped)),
             .favorites(.delegate(.openDownloadsTapped)):
            state.selectedTab = .downloads
            return .send(.downloads(.refreshButtonTapped))

        case .browse(.delegate(.openTrashTapped)),
             .sharedBrowse(.delegate(.openTrashTapped)),
             .favorites(.delegate(.openTrashTapped)),
             .downloads(.delegate(.openTrashTapped)):
            #if os(macOS)
                return .send(.tabSelected(.trash))
            #else
                state.selectedTab = .browse
                return .send(.browse(.openTrash))
            #endif

        case .trash(.delegate(.restored)):
            return .send(.browse(.pathStackRefreshRequested))

        case let .trash(.delegate(.openPath(path, title))):
            return Self.open(path, title: title, in: &state)

        default:
            return reduceBrowseAndShared(&state, action)
        }
    }

    func reduceBrowseAndShared(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .browse(.delegate(.openSharedWithMe)), .sharedBrowse(.delegate(.openSharedWithMe)):
            return .send(.sharedWithMeRequested)

        case let .shared(.delegate(.openFolder(path, title))),
             let .sharedBrowse(.delegate(.openOutsideShare(path, title))),
             let .browse(.delegate(.openOutsideShare(path, title))):
            return Self.open(path, title: title, in: &state)

        case .browse(.delegate(.launchFolderMissing)):
            guard let missing = state.launchFolder else { return .none }
            state.launchFolderNotice = L10n.Browse.launchFolderMissing(LaunchFolder.name(of: missing))
            return LaunchFolder.save(
                nil,
                to: state.$launchFolder,
                accountID: state.browse.root.cacheScope,
                client: launchFolders
            )

        case .browse(.delegate(.goToSharedTab)),
             .sharedBrowse(.delegate(.goToSharedTab)),
             .favorites(.delegate(.goToSharedTab)),
             .downloads(.delegate(.goToSharedTab)):
            state.selectedTab = .shared
            state.shared.segment = .byMe
            return .send(.shared(.refreshRequested))

        case .settings(.delegate(.signOutButtonTapped)):
            return .send(.delegate(.signOutButtonTapped))

        case let .settings(.delegate(.switchAccount(id))):
            return .send(.delegate(.switchAccount(id)))

        case let .settings(.delegate(.removeAccount(id))):
            return .send(.delegate(.removeAccount(id)))

        case let .settings(.delegate(.requireSignInChanged(accountID, requireSignIn))):
            return .send(.delegate(.requireSignInChanged(accountID: accountID, requireSignIn)))

        case let .settings(.delegate(.addAccountRequested(serverURL))):
            return .send(.delegate(.addAccountRequested(on: serverURL)))

        default:
            return reduceSettings(&state, action)
        }
    }

    func reduceSettings(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .settings(.delegate(.allDownloadsRemoved)):
            state.downloads.downloads = []
            return .none

        case let .settings(.delegate(.startOfflineDownload(items))):
            return .send(.offline(.startDownload(items)))

        case .settings(.delegate(.cancelOfflineDownload)):
            return .send(.offline(.cancelTapped))

        case .settings(.delegate(.openDownloadQueue)):
            return .send(.transferSheetPresented(.downloads))

        case .settings(.delegate(.resyncOffline)):
            return .send(.offline(.resyncTapped))

        case .settings(.delegate(.removeOfflineFiles)):
            return .send(.offline(.removeAllOfflineTapped))

        case .settings(.delegate(.offlineRootsRemoved)):
            return .send(.offline(.pinnedRootsRemoved))

        case .recentFoldersCleared:
            state.recentFolders = []
            return .none

        default:
            return .none
        }
    }
}
