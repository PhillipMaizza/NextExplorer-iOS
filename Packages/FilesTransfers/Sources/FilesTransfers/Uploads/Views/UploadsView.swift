import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SampleData
import SwiftUI

/// The full upload queue, opened by tapping the persistent progress bar. One row per file with
/// live progress, a cancel button while it runs, and retry on failure.
public struct UploadsView: View {
    @Bindable var store: StoreOf<UploadsFeature>
    let close: () -> Void
    var onUploadMore: (() -> Void)?
    #if os(macOS)
        @Environment(\.locale) private var locale
    #endif

    public init(store: StoreOf<UploadsFeature>, close: @escaping () -> Void, onUploadMore: (() -> Void)? = nil) {
        self.store = store
        self.close = close
        self.onUploadMore = onUploadMore
    }

    public var body: some View {
        #if os(macOS)
            MacTransferQueueSheet(
                icon: IconKit.upload,
                title: L10n.Uploads.navigationTitle,
                summary: summary,
                progress: store.overallProgress,
                rows: rows,
                emptyMessage: L10n.Uploads.emptyList,
                canClear: store.hasCompletedJobs,
                canRetryFailed: store.failedCount > 0,
                onCancel: cancel,
                onRetry: retry,
                onUploadMore: onUploadMore,
                onRetryFailed: { store.send(.retryAllFailedButtonTapped, animation: DSMotion.listDiff) },
                onClear: { store.send(.clearCompletedButtonTapped, animation: DSMotion.listDiff) },
                isMinimizable: store.isActive,
                onClose: close
            )
        #else
            PhoneTransferQueueSheet(
                title: L10n.Uploads.navigationTitle,
                rows: rows,
                emptyIcon: IconKit.upload,
                emptyMessage: L10n.Uploads.emptyList,
                emptyTitle: L10n.Uploads.emptyTitle,
                emptyHint: L10n.Uploads.emptyHint,
                canClear: store.hasClearableJobs,
                onCancel: cancel,
                onRetry: retry,
                onClear: clear,
                onClose: close
            )
        #endif
    }

    private var rows: [TransferQueueRow] {
        store.jobs.map { job in
            TransferQueueRow(
                id: job.id,
                name: job.fileName,
                status: job.status.queueStatus(
                    progress: job.progress,
                    timeLeft: timeLeft(job),
                    destination: job.destination
                ),
                subtitle: size(job)
            )
        }
    }

    #if os(macOS)
        private var summary: TransferQueueSummary {
            TransferQueueSummary(
                done: L10n.Uploads.summary(store.completedCount, store.jobs.count),
                failure: store.failedCount > 0 ? TransferFailureText.uploads(store.failedCount) : nil,
                timeLeft: DownloadProgressText.timeLeft(store.estimatedSecondsRemaining, locale: locale)
            )
        }
    #endif

    private func size(_ job: UploadsFeature.UploadJob) -> String? {
        #if os(macOS)
            job.size.map { DownloadProgressText.bytes($0, locale: locale) }
        #else
            nil
        #endif
    }

    private func timeLeft(_ job: UploadsFeature.UploadJob) -> String? {
        #if os(macOS)
            DownloadProgressText.timeLeft(job.estimatedSecondsRemaining, locale: locale)
        #else
            nil
        #endif
    }

    private func cancel(_ id: UUID) {
        store.send(.cancelJobButtonTapped(id: id), animation: DSMotion.listDiff)
    }

    private func retry(_ id: UUID) {
        store.send(.retryButtonTapped(id: id), animation: DSMotion.listDiff)
    }

    private func clear() {
        store.send(.clearFinishedButtonTapped, animation: DSMotion.listDiff)
    }
}

#Preview {
    UploadsView(
        store: Store(initialState: UploadsFeature.State(serverURL: SampleServer.exampleURL)) {
            UploadsFeature()
        },
        close: {}
    )
}
