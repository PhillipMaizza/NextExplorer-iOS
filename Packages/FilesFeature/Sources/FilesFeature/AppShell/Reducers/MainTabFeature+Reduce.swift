import ComposableArchitecture
import CoreModels
import Foundation
import Localization
import NetworkClient
import ShareUploads

extension MainTabFeature {
    func reduceMainTab(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .tabSelected(tab):
            state.selectedTab = tab
            switch tab {
            case .trash: return Self.refreshTrashIfLoaded(state)
            case .shared where state.shared.phase.hasLoaded:
                return .send(.shared(.segmentChanged(state.shared.segment)))
            default: return .none
            }

        case .sharedWithMeRequested:
            state.selectedTab = .shared
            state.sharedBrowse.path.removeAll()
            return .send(.shared(.segmentChanged(.withMe)))

        case .refreshMenuTapped where state.isBrowsingReceivedShare:
            return .send(.sharedBrowse(.refreshVisibleFolder))

        case .newFolderRequested where state.isBrowsingReceivedShare:
            return .send(.sharedBrowse(.newFolderInVisibleFolder))

        case .newFileRequested where state.isBrowsingReceivedShare:
            return .send(.sharedBrowse(.newFileInVisibleFolder))

        case let .folderCommandRequested(command) where state.isBrowsingReceivedShare:
            return .send(.sharedBrowse(.commandInVisibleFolder(command)))

        case .backRequested where state.isBrowsingReceivedShare:
            return .send(.sharedBrowse(.goBack))

        case .forwardRequested where state.selectedTab == .shared && state.sharedBrowse.canGoForward:
            return .send(.sharedBrowse(.goForward))

        case .enclosingFolderRequested where state.isBrowsingReceivedShare:
            return .send(.sharedBrowse(.goToEnclosingFolder))

        default:
            return reduceRefreshSelectedTabAndNewFolderRequested(&state, action)
        }
    }

    func reduceRefreshSelectedTabAndNewFolderRequested(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .refreshMenuTapped:
            switch state.selectedTab {
            case .browse: return .send(.browse(.refreshVisibleFolder))
            case .favorites: return .send(.favorites(.refreshButtonTapped))
            case .shared: return .send(.shared(.refreshRequested))
            case .downloads: return .send(.downloads(.refreshButtonTapped))
            case .settings: return .none
            case .trash: return .send(.trash(.refreshPulled))
            }

        case .newFolderRequested:
            guard state.selectedTab == .browse else { return .none }
            return .send(.browse(.newFolderInVisibleFolder))

        case .newFileRequested:
            guard state.selectedTab == .browse else { return .none }
            return .send(.browse(.newFileInVisibleFolder))

        case let .folderCommandRequested(command):
            guard state.selectedTab == .browse else { return .none }
            return .send(.browse(.commandInVisibleFolder(command)))

        case .backRequested:
            switch state.selectedTab {
            case .browse: return .send(.browse(.goBack))
            case .favorites: return .send(.favorites(.stack(.goBack)))
            case .trash: return Self.trashFolderUp(state)
            case .downloads: return .send(.downloads(.stack(.goBack)))
            case .shared, .settings: return .none
            }

        case .forwardRequested:
            switch state.selectedTab {
            case .browse: return .send(.browse(.goForward))
            case .favorites: return .send(.favorites(.stack(.goForward)))
            case .downloads: return .send(.downloads(.stack(.goForward)))
            case .shared, .settings, .trash: return .none
            }

        default:
            return reduceCloseInspectorRequestedAndGoToFolderPrompted(&state, action)
        }
    }

    func reduceCloseInspectorRequestedAndGoToFolderPrompted(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .closeInspectorRequested:
            return Self.closeInspector(state)

        case .goToFolderPrompted:
            if state.macPrompt?.is(\.goToFolder) != true {
                state.macPrompt = .goToFolder(GoToFolderFeature.State())
            }
            return .none

        case .goToFolderDismissed:
            if state.macPrompt?.is(\.goToFolder) == true {
                state.macPrompt = nil
            }
            return .none

        case let .goToFolderRequested(rawPath):
            state.macPrompt = nil
            guard let path = Self.goToFolderPath(rawPath) else { return .none }
            guard ReceivedShareSpace.shareRoot(of: path) == nil else {
                return Self.open(path, title: (path as NSString).lastPathComponent, in: &state)
            }
            state.selectedTab = .browse
            return .send(.browse(.goToPath(path)))

        case .spotlightToggled where state.macPrompt?.is(\.spotlight) == true:
            state.macPrompt = nil
            return .none

        case .spotlightToggled, .spotlightOpened:
            if state.macPrompt?.is(\.spotlight) != true {
                state.macPrompt = .spotlight(SpotlightFeature.State(
                    serverURL: state.browse.root.serverURL,
                    basePath: state.selectedTab == .browse ? state.browse.currentDirectoryPath : ""
                ))
            }
            return .none

        default:
            return reduceMacPrompt(&state, action)
        }
    }

    func reduceMacPrompt(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .macPrompt(.presented(.spotlight(.delegate(.openResult(result))))):
            state.macPrompt = nil
            state.selectedTab = .browse
            return .send(.browse(.navigateToItem(
                folder: result.isDirectory ? result.id : result.path,
                title: result.isDirectory ? result.name : result.enclosingFolderTitle,
                revealing: result.isDirectory ? nil : result.id
            )))

        case .macPrompt(.presented(.spotlight(.delegate(.closed)))):
            state.macPrompt = nil
            return .none

        case .macPrompt:
            return .none

        case .enclosingFolderRequested:
            switch state.selectedTab {
            case .browse: return .send(.browse(.goToEnclosingFolder))
            case .favorites: return .send(.favorites(.stack(.goToEnclosingFolder)))
            case .trash: return Self.trashFolderUp(state)
            case .downloads: return .send(.downloads(.stack(.goBack)))
            case .shared, .settings: return .none
            }

        case .sharedFilesReceived:
            return Self.drainSharedFileInbox(&state)

        case let .browse(.delegate(.uploadRequested(files))),
             let .sharedBrowse(.delegate(.uploadRequested(files))),
             let .favorites(.delegate(.uploadRequested(files))),
             let .downloads(.delegate(.uploadRequested(files))):
            return .send(.uploads(.enqueue(files)))

        default:
            return reduceBrowse(&state, action)
        }
    }

    func reduceBrowse(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .browse(.delegate(.downloadRequested(items))),
             let .shared(.delegate(.downloadRequested(items))),
             let .sharedBrowse(.delegate(.downloadRequested(items))),
             let .favorites(.delegate(.downloadRequested(items))),
             let .downloads(.delegate(.downloadRequested(items))):
            .send(.downloadQueue(.enqueue(items)))

        case let .browse(.delegate(.saveRequested(requests))),
             let .sharedBrowse(.delegate(.saveRequested(requests))),
             let .favorites(.delegate(.saveRequested(requests))),
             let .downloads(.delegate(.saveRequested(requests))):
            .send(.downloadQueue(.enqueueSaves(requests)))

        case .downloadQueue(.delegate(.itemSaved)):
            .merge(
                .send(.downloads(.refreshButtonTapped)),
                .send(.browse(.offlineAvailabilityChanged)),
                .send(.sharedBrowse(.offlineAvailabilityChanged)),
                .send(.favorites(.stack(.offlineAvailabilityRequested))),
                .send(.favorites(.offlineAvailabilityChanged)),
                .send(.downloads(.stack(.offlineAvailabilityRequested)))
            )

        default:
            reduceDownloadQueueAndOpenDownloadsTab(&state, action)
        }
    }

    func reduceDownloadQueueAndOpenDownloadsTab(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .downloadQueue(.delegate(.queueFinished(summary))):
            guard summary.failedCount == 0, summary.savedCount > 0 else { return .none }
            #if os(macOS)
                if let savedURL = summary.lastSavedURL {
                    state.lastSavedDownloadURL = savedURL
                    state.downloadToast = Self.macSavedMessage(
                        count: summary.savedCount,
                        lastSavedURL: savedURL
                    )
                    return .none
                }
                state.downloadToast = summary.savedCount == 1
                    ? L10n.DownloadQueue.savedOne
                    : L10n.DownloadQueue.savedMany(summary.savedCount)
            #endif
            return .none

        case .openDownloadsTab:
            state.downloadToast = nil
            if state.transferSheet == .downloads {
                state.transferSheet = nil
            }
            state.selectedTab = .downloads
            return .send(.downloads(.refreshButtonTapped))

        case .downloadToastDismissed:
            state.downloadToast = nil
            return .none

        default:
            return reduceTransferToasts(&state, action)
        }
    }

    func reduceTransferToasts(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .transferToastClosed(queue):
            state.closedTransfers.insert(queue)
            return .none

        case let .transferToastShowAllTapped(queue):
            state.closedTransfers.remove(queue)
            state.transferSheet = queue
            return .none

        case .offlineRunRevealElapsed:
            if state.offlineProgress.isActive {
                state.offlineRunReveal = .shown
            }
            return .none

        default:
            return reduceMacWindowActions(&state, action)
        }
    }

    func reduceMacWindowActions(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .titleBarDoubleClicked:
            #if os(macOS)
                let window = window
                return .run { _ in await window.titleBarDoubleClicked() }
            #else
                return .none
            #endif

        case .savedDownloadRevealTapped:
            #if os(macOS)
                guard let url = state.lastSavedDownloadURL else { return .none }
                let finder = finder
                return .run { _ in await finder.reveal(url) }
            #else
                return .none
            #endif

        default:
            return reduceTransferSheet(&state, action)
        }
    }

    func reduceTransferSheet(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .transferSheetPresented(queue):
            state.transferSheet = queue
            return .none

        case .uploads(.cancelJobTapped), .uploads(.cancelAllTapped), .uploads(.clearFinishedTapped),
             .uploads(.clearCompletedTapped):
            if state.uploads.jobs.isEmpty, state.transferSheet == .uploads {
                state.transferSheet = nil
            }
            return .none

        case .downloadQueue(.cancelJobTapped), .downloadQueue(.cancelAllTapped),
             .downloadQueue(.clearFinishedTapped), .downloadQueue(.clearCompletedTapped):
            if state.downloadQueue.jobs.isEmpty, state.transferSheet == .downloads {
                state.transferSheet = nil
            }
            return .none

        default:
            return reduceNotices(&state, action)
        }
    }

    func reduceNotices(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .accountsSignedOut(names):
            state.signedOutNotice = L10n.Error.accountsSignedOut(names.formatted(.list(type: .and)))
            return .none

        case .signedOutNoticeDismissed:
            state.signedOutNotice = nil
            return .none

        case .saveFailed:
            state.saveFailedNotice = L10n.Common.saveFailed
            return .none

        case .saveFailedNoticeDismissed:
            state.saveFailedNotice = nil
            return .none

        default:
            return reduceSignedOutAddAccountTappedAndUploads(&state, action)
        }
    }

    func reduceSignedOutAddAccountTappedAndUploads(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .signedOutAddAccountTapped:
            state.signedOutNotice = nil
            return .send(.delegate(.addAccountRequested(on: nil)))

        case let .uploads(.delegate(.queueFinished(summary))):
            var effects: [Effect<Action>] = []
            for path in summary.changedPaths {
                effects.append(.send(.browse(.refreshDirectory(path: path))))
                effects.append(.send(.sharedBrowse(.refreshDirectory(path: path))))
                effects.append(.send(.favorites(.stack(.refreshRequested(path: path)))))
            }
            if summary.failedCount == 0, summary.uploadedCount > 0 {
                let message = summary.uploadedCount == 1
                    ? L10n.Uploads.complete
                    : L10n.Uploads.completeMany(summary.uploadedCount)
                let alreadyThere = summary.lastDestination == state.visibleFolderPath
                state.uploadToast = UploadToast(
                    message: message,
                    openDestination: alreadyThere ? nil : summary.lastDestination
                )
            }
            if summary.uploadedCount > 0 {
                effects.append(.send(.offline(.uploadsLanded(destinations: summary.changedPaths))))
            }
            return .merge(effects)

        case let .uploadToastOpenTapped(destination):
            state.uploadToast = nil
            let title = destination.isEmpty
                ? L10n.Browse.navigationTitle
                : (destination as NSString).lastPathComponent
            return Self.open(destination, title: title, in: &state)

        case .uploadToastDismissed:
            state.uploadToast = nil
            return .none

        default:
            return reduceAppBecameActive(&state, action)
        }
    }
}
