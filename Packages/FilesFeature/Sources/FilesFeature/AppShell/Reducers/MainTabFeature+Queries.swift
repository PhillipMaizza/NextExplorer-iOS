import ComposableArchitecture
import CoreModels
import FilesSettings
import FilesShared
import FilesSupport
import FilesTransfers
import Foundation
import Localization
import NetworkClient
import ShareUploads

extension MainTabFeature.State {
    var failureNotice: String? {
        saveFailedNotice ?? (lostShareUploads > 0 ? TransferFailureText.uploads(lostShareUploads) : nil)
    }

    var isOfflineFailureVisible: Bool {
        if case .failed = offlineProgress.phase { true } else { false }
    }
}

extension MainTabFeature.State {
    var isTransferRingVisible: Bool {
        uploads.isBarVisible || downloadQueue.isBarVisible || offlineProgress.isActive
            || offlineProgress.phase == .waitingForNetwork || isOfflineFailureVisible
    }

    var hasTransferFailures: Bool {
        uploads.failedCount + downloadQueue.failedCount > 0 || isOfflineFailureVisible
    }

    var transferRingActivity: TransferRing.Activity {
        if uploads.isActive || downloadQueue.isActive || offlineProgress.isActive {
            return .running(transferRingProgress)
        }
        if hasTransferFailures { return .failed }
        return offlineProgress.phase == .waitingForNetwork ? .paused : .running(transferRingProgress)
    }

    var transferRingProgress: Double? {
        if uploads.isActive { return uploads.overallProgress }
        return offlineProgress.isActive && !downloadQueue.isActive
            ? offlineProgress.barProgress
            : downloadQueue.overallProgress
    }

    var transferSheetEntry: TransferQueue {
        if uploads.isActive || (!downloadQueue.isActive && uploads.failedCount > 0) { .uploads } else { .downloads }
    }

    enum TransferMessage: Equatable {
        case running
        case failed
    }

    func transferMessage(_ queue: TransferQueue, isRegularLayout: Bool) -> TransferMessage? {
        guard transfers.transferSheet != queue else { return nil }
        let isRunning = switch queue {
        case .uploads: uploads.isActive
        case .downloads: downloadQueue.isActive || offlineProgress.isActive
        }
        let hasFailed = switch queue {
        case .uploads: uploads.failedCount > 0
        case .downloads: downloadQueue.failedCount > 0 || isOfflineFailureVisible
        }
        guard !isRunning else { return isRegularLayout ? .running : nil }
        return hasFailed ? .failed : nil
    }

    var showsDownloadActivity: Bool {
        if downloadQueue.isBarVisible {
            return true
        }
        switch offlineProgress.phase {
        case .preparing, .downloading, .failed: return true
        case .idle, .completed, .waitingForNetwork: return false
        }
    }
}

extension OfflineDownloadProgress.Phase {
    var isFailure: Bool {
        if case .failed = self { true } else { false }
    }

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
            return .send(.favorites(.closeInspectorRequested))
        case .downloads:
            return .send(.downloads(.closeInspectorRequested))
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
        case .favorites: favorites.stack.path.last.map(\.isInspectorOpen) ?? (favorites.inspector.infoItem != nil)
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
