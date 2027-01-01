#if os(iOS)
    import ComposableArchitecture
    import DesignSystem
    import FilesSupport
    import Localization
    import SampleData
    import SwiftUI

    public struct TransfersSheet: View {
        let uploads: StoreOf<UploadsFeature>
        let downloads: StoreOf<DownloadQueueFeature>
        let selected: TransferQueue
        let onSelect: (TransferQueue) -> Void
        let onSignIn: () -> Void
        let onAddCertificate: () -> Void
        let onReviewCertificate: () -> Void
        let close: () -> Void
        @Environment(\.openURL) private var openURL
        @Environment(\.locale) private var locale

        public init(
            uploads: StoreOf<UploadsFeature>,
            downloads: StoreOf<DownloadQueueFeature>,
            selected: TransferQueue,
            onSelect: @escaping (TransferQueue) -> Void,
            onSignIn: @escaping () -> Void,
            onAddCertificate: @escaping () -> Void,
            onReviewCertificate: @escaping () -> Void,
            close: @escaping () -> Void
        ) {
            self.uploads = uploads
            self.downloads = downloads
            self.selected = selected
            self.onSelect = onSelect
            self.onSignIn = onSignIn
            self.onAddCertificate = onAddCertificate
            self.onReviewCertificate = onReviewCertificate
            self.close = close
        }

        public var body: some View {
            switch selected {
            case .uploads: sheet(uploadsQueue)
            case .downloads: sheet(downloadsQueue)
            }
        }

        private func sheet(_ queue: Queue) -> some View {
            PhoneTransferQueueSheet(
                selected: selected,
                total: queue.total,
                rows: queue.rows,
                emptyIcon: selected.icon,
                emptyTitle: queue.emptyTitle,
                emptyHint: queue.emptyHint,
                canClear: queue.canClear,
                cancelAllTitle: selected.cancelTitle,
                canRetryFailed: queue.canRetryFailed,
                onSelect: onSelect,
                onCancelAll: queue.askToCancelAll,
                onRetryFailed: queue.retryFailed,
                onCancel: queue.cancel,
                onRetry: queue.retry,
                onRemedy: { remedy in
                    switch remedy {
                    case .signIn: onSignIn()
                    case .addCertificate: onAddCertificate()
                    case .openSettings: URL(string: UIApplication.openSettingsURLString).map { openURL($0) }
                    case .fixCertificate: onReviewCertificate()
                    case .retry: break
                    }
                },
                onClear: queue.clear,
                onClose: close
            )
            .dsAlert(isShown: queue.question == .cancelAll) {
                DSAlertSheet(
                    icon: .warning,
                    title: selected.cancelQuestion,
                    message: L10n.Transfers.cancelAllMessage,
                    confirmTitle: selected.cancelTitle,
                    dismissTitle: L10n.Transfers.keepGoing,
                    role: .destructive,
                    onConfirm: queue.cancelAll,
                    onDismiss: queue.keepGoing
                )
            }
        }

        private var uploadsQueue: Queue {
            Queue(
                total: uploads.state.queueTotal(locale: locale),
                rows: uploads.state.jobs.map { job in
                    TransferQueueRow(
                        id: job.id,
                        name: job.upload.fileName,
                        status: job.status.queueStatus(
                            progress: job.progress,
                            detail: job.upload.size.map {
                                DownloadProgressText.progress(
                                    received: Int64(Double($0) * job.progress),
                                    total: $0,
                                    locale: locale
                                )
                            },
                            destination: job.upload.destination
                        ),
                        subtitle: job.upload.size.map { DownloadProgressText.bytes($0, locale: locale) },
                        file: PickedFile(
                            id: job.id,
                            fileURL: job.upload.fileURL,
                            fileName: job.upload.fileName,
                            size: job.upload.size ?? .zero
                        )
                    )
                },
                emptyTitle: L10n.Uploads.emptyTitle,
                emptyHint: L10n.Uploads.emptyHint,
                canClear: uploads.hasClearableJobs,
                canRetryFailed: uploads.canRetryFailed,
                question: uploads.question,
                askToCancelAll: { uploads.send(.cancelAllQuestionRequested) },
                keepGoing: { uploads.send(.cancelAllQuestionDismissed) },
                cancelAll: { uploads.send(.cancelAllButtonTapped, animation: DSMotion.listDiff) },
                retryFailed: { uploads.send(.retryAllFailedButtonTapped, animation: DSMotion.listDiff) },
                cancel: { uploads.send(.cancelJobButtonTapped(id: $0), animation: DSMotion.listDiff) },
                retry: { uploads.send(.retryButtonTapped(id: $0), animation: DSMotion.listDiff) },
                clear: { uploads.send(.clearFinishedButtonTapped, animation: DSMotion.listDiff) }
            )
        }

        private var downloadsQueue: Queue {
            Queue(
                total: downloads.state.queueTotal(locale: locale),
                rows: downloads.state.queueRows(locale: locale),
                emptyTitle: L10n.DownloadQueue.emptyTitle,
                emptyHint: L10n.DownloadQueue.emptyHint,
                canClear: downloads.hasClearableJobs,
                canRetryFailed: downloads.canRetryFailed,
                question: downloads.question,
                askToCancelAll: { downloads.send(.cancelAllQuestionRequested) },
                keepGoing: { downloads.send(.cancelAllQuestionDismissed) },
                cancelAll: { downloads.send(.cancelAllButtonTapped, animation: DSMotion.listDiff) },
                retryFailed: { downloads.send(.retryAllFailedButtonTapped, animation: DSMotion.listDiff) },
                cancel: { downloads.send(.cancelJobButtonTapped(id: $0), animation: DSMotion.listDiff) },
                retry: { downloads.send(.retryButtonTapped(id: $0), animation: DSMotion.listDiff) },
                clear: { downloads.send(.clearFinishedButtonTapped, animation: DSMotion.listDiff) }
            )
        }
    }

    private struct Queue {
        let total: TransferQueueTotal?
        let rows: [TransferQueueRow]
        let emptyTitle: String
        let emptyHint: String
        let canClear: Bool
        let canRetryFailed: Bool
        let question: TransferQueueQuestion?
        let askToCancelAll: () -> Void
        let keepGoing: () -> Void
        let cancelAll: () -> Void
        let retryFailed: () -> Void
        let cancel: (UUID) -> Void
        let retry: (UUID) -> Void
        let clear: () -> Void
    }

    #Preview {
        TransfersSheet(
            uploads: Store(initialState: UploadsFeature.State(serverURL: SampleServer.exampleURL)) { UploadsFeature() },
            downloads: Store(initialState: DownloadQueueFeature.State(serverURL: SampleServer.exampleURL)) {
                DownloadQueueFeature()
            },
            selected: .uploads,
            onSelect: { _ in },
            onSignIn: {},
            onAddCertificate: {},
            onReviewCertificate: {},
            close: {}
        )
    }
#endif
