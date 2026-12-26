import ComposableArchitecture
import CoreModels
import FilesSettings
import FilesShared
import FilesSupport
import FilesTrash
import Foundation
import Localization
import NetworkClient
import ShareUploads

extension MainTabFeature {
    func reduceAppBecameActive(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .session(.delegate(.becameActive)):
            .merge(
                .send(.browse(.pathStackRefreshRequested)),
                .send(.sharedBrowse(.pathStackRefreshRequested)),
                .send(.favorites(.stack(.refreshAllRequested))),
                .send(.uploads(.appResumed)),
                .send(.settings(.preferences(.loadPreferences))),
                queueDeferredShares(state),
                .send(.offline(.autoSync(force: false)))
            )

        default:
            reduceObserveConnectivity(&state, action)
        }
    }

    func reduceObserveConnectivity(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .userChanged(user):
            state.$isAdmin.withLock { $0 = user.isAdmin }
            return .send(.settings(.userChanged(user)))

        case .task:
            let sharedFiles = Self.drainSharedFileInbox(&state)
            state.$offlineProgress.withLock { $0 = OfflineDownloadProgress() }
            return .merge(
                sharedFiles,
                .send(.settings(.preferences(.loadPreferences))),
                .send(.offline(.autoSync(force: false))),
                queueDeferredShares(state),
                .send(.session(.task)),
                .send(.delegate(.started))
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
        case .session(.delegate(.connectivityRestored)):
            return .merge(
                .send(.browse(.pathStackRefreshRequested)),
                .send(.sharedBrowse(.pathStackRefreshRequested)),
                .send(.favorites(.refreshButtonTapped)),
                .send(.favorites(.stack(.refreshAllRequested))),
                .send(.shared(.refreshRequested)),
                .send(.offline(.autoSync(force: true))),
                .send(.trash(.refreshIfLoaded))
            )

        case .browse(.delegate(.favoritesChanged)),
             .sharedBrowse(.delegate(.favoritesChanged)),
             .favorites(.delegate(.favoritesChanged)),
             .downloads(.delegate(.favoritesChanged)):
            return .send(.favorites(.refreshButtonTapped))

        case .browse(.delegate(.openDownloadsButtonTapped)),
             .sharedBrowse(.delegate(.openDownloadsButtonTapped)),
             .favorites(.delegate(.openDownloadsButtonTapped)):
            state.selectedTab = .downloads
            return .send(.downloads(.refreshButtonTapped))

        case .browse(.delegate(.openTrashButtonTapped)),
             .sharedBrowse(.delegate(.openTrashButtonTapped)),
             .favorites(.delegate(.openTrashButtonTapped)),
             .downloads(.delegate(.openTrashButtonTapped)):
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

        case let .downloads(.delegate(.showInEnclosingFolder(path))):
            return Self.showInEnclosingFolder(path, in: &state)

        case .browse(.delegate(.launchFolderInfoRequested)),
             .sharedBrowse(.delegate(.launchFolderInfoRequested)),
             .favorites(.delegate(.launchFolderInfoRequested)),
             .downloads(.delegate(.launchFolderInfoRequested)):
            return .send(.launchFolderChoice(.infoRequested))

        case .browse(.delegate(.launchFolderMissing)):
            return .send(.launchFolderChoice(.missingReported))

        case let .browse(.delegate(.launchFolderToggleRequested(path))),
             let .sharedBrowse(.delegate(.launchFolderToggleRequested(path))),
             let .favorites(.delegate(.launchFolderToggleRequested(path))),
             let .downloads(.delegate(.launchFolderToggleRequested(path))):
            return .send(.launchFolderChoice(.toggleRequested(path: path)))

        case .browse(.delegate(.goToSharedTab)),
             .sharedBrowse(.delegate(.goToSharedTab)),
             .favorites(.delegate(.goToSharedTab)),
             .downloads(.delegate(.goToSharedTab)):
            state.selectedTab = .shared
            return .send(.shared(.byMeRefreshRequested))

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
            return .send(.downloads(.allDownloadsRemoved))

        case let .settings(.delegate(.startOfflineDownload(items))):
            return .send(.offline(.startDownload(items)))

        case .settings(.delegate(.cancelOfflineDownload)):
            return .send(.offline(.cancelButtonTapped))

        case .settings(.delegate(.openDownloadQueue)):
            return .send(.transfers(.transferSheetPresented(.downloads)))

        case .settings(.delegate(.resyncOffline)):
            return .send(.offline(.resyncButtonTapped))

        case .settings(.delegate(.removeOfflineFiles)):
            return .send(.offline(.removeAllOfflineButtonTapped))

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
