import ComposableArchitecture
import CoreModels
import FilesSettings
import FilesShared
import FilesSupport
import FilesTransfers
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
            @Shared(.unfinishedUploads) var unfinishedUploads
            if unfinishedUploads > 0, state.uploads.jobs.isEmpty {
                state.saveFailedNotice = TransferFailureText.uploads(unfinishedUploads)
                $unfinishedUploads.withLock { $0 = 0 }
            }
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
            .send(.sharedWithMeRequested)

        case let .shared(.delegate(.openFolder(path, title))),
             let .sharedBrowse(.delegate(.openOutsideShare(path, title))),
             let .browse(.delegate(.openOutsideShare(path, title))):
            Self.open(path, title: title, in: &state)

        case let .downloads(.delegate(.showInEnclosingFolder(path))):
            Self.showInEnclosingFolder(path, in: &state)

        case .browse(.delegate(.launchFolderMissing)):
            .send(.launchFolderChoice(.missingReported))

        case .settings(.delegate(.signOutButtonTapped)):
            .send(.delegate(.signOutButtonTapped))

        case let .settings(.delegate(.switchAccount(id))):
            .send(.delegate(.switchAccount(id)))

        case let .settings(.delegate(.removeAccount(id))):
            .send(.delegate(.removeAccount(id)))

        case let .settings(.delegate(.requireSignInChanged(accountID, requireSignIn))):
            .send(.delegate(.requireSignInChanged(accountID: accountID, requireSignIn)))

        case let .settings(.delegate(.addAccountRequested(serverURL))):
            .send(.delegate(.addAccountRequested(on: serverURL)))

        default:
            reduceSettings(&state, action)
        }
    }

    func reduceSettings(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .settings(.delegate(.allDownloadsRemoved)):
            return .send(.downloads(.allDownloadsRemoved))

        case .settings(.delegate(.downloadsRemovalFailed)):
            state.saveFailedNotice = L10n.Error.deleteFailed
            return .send(.downloads(.refreshButtonTapped))

        case let .settings(.delegate(.offline(.startOfflineDownload(items)))):
            return .send(.offline(.startDownload(items)))

        case .settings(.delegate(.offline(.cancelOfflineDownload))):
            return .send(.offline(.cancelButtonTapped))

        case .settings(.delegate(.offline(.openDownloadQueue))):
            return .send(.transfers(.transferSheetPresented(.downloads)))

        case .settings(.delegate(.offline(.resyncOffline))):
            return .send(.offline(.resyncButtonTapped))

        case .settings(.delegate(.offline(.removeOfflineFiles))):
            return .send(.offline(.removeAllOfflineButtonTapped))

        case .settings(.delegate(.offline(.offlineRootsRemoved))):
            return .send(.offline(.pinnedRootsRemoved))

        case .recentFoldersCleared:
            state.recentFolders = []
            return .none

        default:
            return .none
        }
    }
}
