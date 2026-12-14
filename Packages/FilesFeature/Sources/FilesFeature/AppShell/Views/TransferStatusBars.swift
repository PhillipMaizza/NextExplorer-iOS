import ComposableArchitecture
import DesignSystem
import FilesSettings
import FilesSupport
import FilesTransfers
import Localization
import SwiftUI

/// The floating upload and download pills stacked above the tab bar. Each shows live progress
/// while its queue runs, or a failed summary with Retry once it drains with failures.
struct TransferStatusBars: View {
    let store: StoreOf<MainTabFeature>
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(spacing: .space8) {
            if store.uploads.isBarVisible {
                uploadStatusBar
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            if store.downloadQueue.isBarVisible {
                downloadStatusBar
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            if store.isOfflineBarVisible {
                offlineStatusBar
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    @ViewBuilder
    private var offlineStatusBar: some View {
        let progress = store.offlineProgress
        if case let .failed(message) = progress.phase {
            TransferFailedBar(
                label: message,
                onRetry: { store.send(.offline(.resyncButtonTapped), animation: DSMotion.stateFade) },
                onDismiss: { store.send(.offline(.dismissStatusButtonTapped), animation: DSMotion.stateFade) },
                onTap: {}
            )
        } else {
            TransferProgressBar(
                icon: IconKit.availableOffline,
                title: progress.barTitle,
                progress: progress.barProgress,
                detail: progress.phase == .downloading
                    ? L10n.Offline.progressCount(progress.currentFileNumber, progress.filesTotal)
                    : nil,
                cancelLabel: L10n.Common.cancel,
                onTap: {},
                onCancelAll: { store.send(.offline(.cancelButtonTapped), animation: DSMotion.stateFade) }
            )
        }
    }

    @ViewBuilder
    private var uploadStatusBar: some View {
        if store.uploads.isActive {
            TransferProgressBar(
                icon: IconKit.upload,
                title: store.uploads.barTitle,
                progress: store.uploads.currentJob?.progress ?? 0,
                cancelLabel: L10n.Uploads.cancelAll,
                onTap: { store.send(.transfers(.transferSheetPresented(.uploads))) },
                onCancelAll: { store.send(.uploads(.cancelAllButtonTapped), animation: DSMotion.stateFade) }
            )
        } else {
            TransferFailedBar(
                label: TransferFailureText.uploads(store.uploads.failedCount),
                onRetry: { store.send(.uploads(.retryAllFailedButtonTapped), animation: DSMotion.stateFade) },
                onDismiss: { store.send(.uploads(.clearFinishedButtonTapped), animation: DSMotion.stateFade) },
                onTap: { store.send(.transfers(.transferSheetPresented(.uploads))) }
            )
        }
    }

    @ViewBuilder
    private var downloadStatusBar: some View {
        let queue = store.downloadQueue
        if queue.isActive {
            TransferProgressBar(
                icon: IconKit.download,
                title: queue.barTitle,
                progress: queue.currentJob?.progress,
                detail: queue.currentJob.flatMap { DownloadProgressText.detail(for: $0, locale: locale) },
                cancelLabel: L10n.DownloadQueue.cancelAll,
                onTap: { store.send(.transfers(.transferSheetPresented(.downloads))) },
                onCancelAll: { store.send(.downloadQueue(.cancelAllButtonTapped), animation: DSMotion.stateFade) }
            )
        } else {
            TransferFailedBar(
                label: TransferFailureText.downloads(queue.failedCount),
                onRetry: { store.send(.downloadQueue(.retryAllFailedButtonTapped), animation: DSMotion.stateFade) },
                onDismiss: { store.send(.downloadQueue(.clearFinishedButtonTapped), animation: DSMotion.stateFade) },
                onTap: { store.send(.transfers(.transferSheetPresented(.downloads))) }
            )
        }
    }
}
