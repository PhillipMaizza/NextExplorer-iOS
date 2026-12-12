import ComposableArchitecture
import CoreModels
import Foundation
import Localization
import NetworkClient
import ShareUploads

extension MainTabFeature.State {
    var isOfflineBarVisible: Bool {
        offlineProgress.phase.shouldShowOfflineBar
    }
}

extension MainTabFeature.State {
    var showsDownloadActivity: Bool {
        if downloadQueue.isBarVisible {
            return true
        }
        switch offlineProgress.phase {
        case .failed: return true
        case .preparing, .downloading: return transfers.offlineRunReveal == .shown
        case .idle, .completed, .waitingForNetwork: return false
        }
    }
}

extension OfflineDownloadProgress.Phase {
    var shouldShowOfflineBar: Bool {
        switch self {
        case .preparing, .downloading, .failed: true
        case .idle, .completed, .waitingForNetwork: false
        }
    }
}

extension MainTabFeature {
    static func closeInspector(_ state: State) -> Effect<Action> {
        switch state.selectedTab {
        case .browse:
            return .send(.browse(.commandInVisibleFolder(.closeInspector)))
        case .favorites:
            guard let id = state.favorites.stack.path.ids.last else { return .send(.favorites(.infoDismissed)) }
            return .send(.favorites(.stack(.path(.element(id: id, action: .inspector(.infoDismissed))))))
        case .downloads:
            guard let id = state.downloads.stack.path.ids.last
            else { return .send(.downloads(.tableSelectionChanged([]))) }
            return .send(.downloads(.stack(.path(.element(id: id, action: .inspector(.infoDismissed))))))
        case .shared:
            guard state.sharedBrowse.path.isEmpty
            else { return .send(.sharedBrowse(.commandInVisibleFolder(.closeInspector))) }
            return .send(.shared(.detailDismissed))
        case .settings, .trash:
            return .none
        }
    }
}

extension MainTabFeature.State {
    var canGoBack: Bool {
        switch selectedTab {
        case .browse: browse.canGoBackFromScreen
        case .favorites: favorites.stack.canGoBack
        case .trash: trash.folder != nil
        case .shared: sharedBrowse.canGoBack
        case .downloads: downloads.stack.canGoBack
        case .settings: false
        }
    }

    var canGoUp: Bool {
        selectedTab == .browse ? browse.trash == nil && browse.canGoBack : canGoBack
    }

    var isInspectorOpen: Bool {
        switch selectedTab {
        case .browse: browse.trash == nil && browse.visibleFolder.isInspectorOpen
        case .favorites: favorites.stack.path.last.map(\.isInspectorOpen) ?? (favorites.infoItem != nil)
        case .downloads: downloads.stack.path.last.map(\.isInspectorOpen) ?? (downloads.inspectedRowID != nil)
        case .shared: sharedBrowse.path.last.map(\.isInspectorOpen) ?? shared.isInspectorOpen
        case .settings, .trash: false
        }
    }

    var canGoForward: Bool {
        switch selectedTab {
        case .browse: browse.canGoForward
        case .favorites: favorites.stack.canGoForward
        case .shared: sharedBrowse.canGoForward
        case .downloads: downloads.stack.canGoForward
        case .settings, .trash: false
        }
    }
}
