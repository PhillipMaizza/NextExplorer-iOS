import ComposableArchitecture
import CoreModels
import FilesSettings
import FilesShared
import FilesSpotlight
import FilesSupport
import FilesTrash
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
            case .trash: return .send(.trash(.refreshIfLoaded))
            case .shared:
                return .send(.shared(.reopened))
            default: return .none
            }

        case .sharedWithMeRequested:
            state.selectedTab = .shared
            return .merge(
                .send(.sharedBrowse(.pathCleared)),
                .send(.shared(.segmentChanged(.withMe)))
            )

        case .refreshMenuButtonTapped where state.isBrowsingReceivedShare:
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
        case .refreshMenuButtonTapped:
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
            case .trash: return .send(.trash(.folderUpRequested))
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
            guard PersonalSpace.receivedShareRoot(of: path) == nil else {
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
            case .trash: return .send(.trash(.folderUpRequested))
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
            reduceTransfers(&state, action)
        }
    }

    func reduceTransfers(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .downloadQueue(.delegate(.queueFinished(summary))):
            return .send(.transfers(.downloadsFinished(summary)))

        case .downloads(.downloadsResponse):
            return .send(.offlineManage(.onAppear))

        case .transfers(.delegate(.showDownloads)):
            state.selectedTab = .downloads
            return .send(.downloads(.refreshButtonTapped))

        case .uploads(.delegate(.queueEmptied)):
            return .send(.transfers(.queueEmptied(.uploads)))

        case .downloadQueue(.delegate(.queueEmptied)):
            return .send(.transfers(.queueEmptied(.downloads)))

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

        default:
            return reduceNotices(&state, action)
        }
    }

    func reduceNotices(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .accountsSignedOut(accounts):
            state.signedOutAccounts = accounts
            return .none

        case .signedOutNoticeDismissed:
            state.signedOutAccounts = []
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

    private func leaveTransfers(_ state: inout State, for request: SettingsFeature.Action) -> Effect<Action> {
        state.selectedTab = .settings
        return .concatenate(.send(.transfers(.transferSheetPresented(nil))), .send(.settings(request)))
    }

    func reduceSignedOutAddAccountTappedAndUploads(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .transferSignInButtonTapped:
            return .concatenate(
                .send(.transfers(.transferSheetPresented(nil))),
                .send(.delegate(.addAccountRequested(on: state.settings.activeAccount.serverURL)))
            )

        case .addCertificateRequested:
            return leaveTransfers(&state, for: .clientCertificateRequested)

        case .certificateReviewRequested:
            return leaveTransfers(&state, for: .serverCertificateRequested)

        case .signedOutSignInButtonTapped:
            let serverURL = state.signedOutAccounts.first?.serverURL
            state.signedOutAccounts = []
            return .send(.delegate(.addAccountRequested(on: serverURL)))

        case let .uploads(.delegate(.queueFinished(summary))):
            var effects: [Effect<Action>] = [
                .send(.transfers(.uploadsFinished(
                    summary,
                    isDestinationVisible: summary.lastDestination == state.visibleFolderPath
                ))),
            ]
            for path in summary.changedPaths {
                effects.append(.send(.browse(.refreshDirectory(path: path))))
                effects.append(.send(.sharedBrowse(.refreshDirectory(path: path))))
                effects.append(.send(.favorites(.stack(.refreshRequested(path: path)))))
            }
            if summary.uploadedCount > 0 {
                effects.append(.send(.offline(.uploadsLanded(destinations: summary.changedPaths))))
            }
            return .merge(effects)

        case let .transfers(.delegate(.openFolder(destination))):
            let title = destination.isEmpty
                ? L10n.Browse.navigationTitle
                : (destination as NSString).lastPathComponent
            return Self.open(destination, title: title, in: &state)

        default:
            return reduceAppBecameActive(&state, action)
        }
    }
}
