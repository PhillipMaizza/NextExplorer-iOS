#if os(macOS)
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
        @Environment(\.locale) private var locale

        public init(store: StoreOf<UploadsFeature>, close: @escaping () -> Void, onUploadMore: (() -> Void)? = nil) {
            self.store = store
            self.close = close
            self.onUploadMore = onUploadMore
        }

        public var body: some View {
            MacTransferQueueSheet(
                icon: IconKit.upload,
                title: L10n.Uploads.navigationTitle,
                summary: summary,
                progress: store.overallProgress,
                rows: rows,
                emptyMessage: L10n.Uploads.emptyList,
                canClear: store.hasCompletedJobs,
                canRetryFailed: store.canRetryFailed,
                onCancel: cancel,
                onRetry: retry,
                onUploadMore: onUploadMore,
                onRetryFailed: { store.send(.retryAllFailedButtonTapped, animation: DSMotion.listDiff) },
                onClear: { store.send(.clearCompletedButtonTapped, animation: DSMotion.listDiff) },
                isMinimizable: store.isActive,
                onClose: close
            )
        }

        private var rows: [TransferQueueRow] {
            store.jobs.map { job in
                TransferQueueRow(
                    id: job.id,
                    name: job.fileName,
                    status: job.status.queueStatus(
                        progress: job.progress,
                        detail: timeLeft(job),
                        destination: job.destination
                    ),
                    subtitle: size(job),
                    file: PickedFile(id: job.id, fileURL: job.fileURL, fileName: job.fileName, size: job.size ?? .zero)
                )
            }
        }

        private var summary: TransferQueueSummary {
            TransferQueueSummary(
                done: L10n.Uploads.summary(store.completedCount, store.jobs.count),
                failure: store.failedCount > 0 ? TransferFailureText.uploads(store.failedCount) : nil,
                timeLeft: DownloadProgressText.timeLeft(store.estimatedSecondsRemaining, locale: locale)
            )
        }

        private func size(_ job: UploadsFeature.UploadJob) -> String? {
            job.size.map { DownloadProgressText.bytes($0, locale: locale) }
        }

        private func timeLeft(_ job: UploadsFeature.UploadJob) -> String? {
            DownloadProgressText.timeLeft(job.estimatedSecondsRemaining, locale: locale)
        }

        private func cancel(_ id: UUID) {
            store.send(.cancelJobButtonTapped(id: id), animation: DSMotion.listDiff)
        }

        private func retry(_ id: UUID) {
            store.send(.retryButtonTapped(id: id), animation: DSMotion.listDiff)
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
#endif
