import ComposableArchitecture
import CoreModels
import Foundation
import Localization
import NetworkClient
import ShareUploads

extension MainTabFeature {
    func reduceAppBecameActive(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .appBecameActive:
            .merge(
                .send(.browse(.syncPathStack)),
                .send(.sharedBrowse(.syncPathStack)),
                .send(.favorites(.syncPathStack)),
                .send(.uploads(.appResumed)),
                .send(.settings(.loadPreferences)),
                queueDeferredShares(state),
                .send(.offline(.autoSync(force: false)))
            )

        default:
            reduceObserveConnectivity(&state, action)
        }
    }

    func reduceObserveConnectivity(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .observeConnectivity:
            state.$offlineProgress.withLock { $0 = OfflineDownloadProgress() }
            let connectivity = connectivity
            let clientCertificateClient = clientCertificateClient
            let certificateOrigin = ClientCertificateOrigin(url: state.browse.root.serverURL)
            return .merge(
                .send(.settings(.loadPreferences)),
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

    func reduceConnectivityRestoredAndBrowse(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .connectivityRestored:
            return .merge(
                .send(.browse(.syncPathStack)),
                .send(.sharedBrowse(.syncPathStack)),
                .send(.favorites(.refreshButtonTapped)),
                .send(.favorites(.syncPathStack)),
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
            return .send(.browse(.syncPathStack))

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

        case .browse, .sharedBrowse, .favorites, .shared, .downloads, .settings, .trash, .uploads,
             .downloadQueue, .offline, .offlineManage, .delegate,
             .deviceExportFinished, .deviceShareFinished:
            return .none

        default:
            return .none
        }
    }
}
