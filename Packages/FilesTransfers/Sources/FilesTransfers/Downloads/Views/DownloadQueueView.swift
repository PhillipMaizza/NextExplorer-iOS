import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSettings
import FilesSupport
import Localization
import SampleData
import SwiftUI

/// The download queue, opened by tapping the progress bar. One row per item with live progress,
/// cancel while it runs, retry on failure, and a shortcut to the Downloads tab.
public struct DownloadQueueView: View {
    @Bindable var store: StoreOf<DownloadQueueFeature>
    let close: () -> Void
    #if os(macOS)
        var activity: OfflineQueueActivity?
    #endif
    @Environment(\.locale) private var locale

    #if os(macOS)
        public init(
            store: StoreOf<DownloadQueueFeature>,
            close: @escaping () -> Void,
            activity: OfflineQueueActivity? = nil
        ) {
            self.store = store
            self.close = close
            self.activity = activity
        }
    #else
        public init(store: StoreOf<DownloadQueueFeature>, close: @escaping () -> Void) {
            self.store = store
            self.close = close
        }
    #endif

    private var queueRows: [TransferQueueRow] {
        store.state.queueRows(locale: locale)
    }

    public var body: some View {
        #if os(macOS)
            MacTransferQueueSheet(
                icon: IconKit.download,
                title: L10n.DownloadQueue.navigationTitle,
                summary: summary,
                progress: store.jobs.isEmpty ? activity?.fraction : store.overallProgress,
                rows: (activity?.row).map { [$0] + queueRows } ?? queueRows,
                emptyMessage: L10n.DownloadQueue.emptyList,
                canClear: store.hasCompletedJobs,
                canRetryFailed: store.failedCount > 0,
                onCancel: { id in
                    if id == activity?.rowID {
                        activity?.cancelRow()
                    } else {
                        cancel(id)
                    }
                },
                onRetry: { id in
                    if id == activity?.rowID {
                        activity?.retryRow()
                    } else {
                        retry(id)
                    }
                },
                onUploadMore: nil,
                onRetryFailed: { store.send(.retryAllFailedButtonTapped, animation: DSMotion.listDiff) },
                onClear: { store.send(.clearCompletedButtonTapped, animation: DSMotion.listDiff) },
                isMinimizable: store.isActive || activity?.isActive == true,
                onClose: close
            )
            .onChange(of: activity?.isActive) { wasActive, isActive in
                guard wasActive == true, isActive == false, store.jobs.isEmpty,
                      activity?.row == nil else { return }
                close()
            }
        #else
            PhoneTransferQueueSheet(
                title: L10n.DownloadQueue.navigationTitle,
                rows: queueRows,
                emptyIcon: IconKit.download,
                emptyMessage: L10n.DownloadQueue.emptyList,
                emptyTitle: L10n.DownloadQueue.emptyTitle,
                emptyHint: L10n.DownloadQueue.emptyHint,
                canClear: store.hasClearableJobs,
                onCancel: cancel,
                onRetry: retry,
                onClear: clear,
                onClose: close
            )
        #endif
    }

    #if os(macOS)
        private var summary: TransferQueueSummary {
            if store.jobs.isEmpty, let activity {
                return activity.summary
            }
            return store.state.queueSummary(locale: locale)
        }
    #endif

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

private extension DownloadQueueFeature.State {
    static func preview(_ jobs: [DownloadQueueFeature.DownloadJob]) -> Self {
        var state = Self(serverURL: SampleServer.exampleURL)
        state.jobs = IdentifiedArray(uniqueElements: jobs)
        return state
    }
}

private func previewJob(
    _ name: String, kind: String, status: TransferJobStatus,
    received: Int64 = 0, expected: Int64? = nil, rate: Double? = nil
) -> DownloadQueueFeature.DownloadJob {
    var job = DownloadQueueFeature.DownloadJob(
        id: UUID(),
        item: FileItem(name: name, path: "Files", dateModified: Date(), size: 0, kind: kind),
        status: status
    )
    job.receivedBytes = received
    job.expectedBytes = expected
    job.bytesPerSecond = rate
    return job
}

#Preview("Mixed") {
    DownloadQueueView(
        store: Store(initialState: .preview([
            previewJob(
                "Holiday.mp4",
                kind: "mp4",
                status: .running,
                received: 420_000_000,
                expected: 1_600_000_000,
                rate: 12_000_000
            ),
            previewJob(SampleName.photos, kind: FileItem.directoryKind, status: .running, received: 312_000_000),
            previewJob("Report.pdf", kind: "pdf", status: .completed, received: 2_400_000),
            previewJob("Big.iso", kind: "iso", status: .failed(SampleName.serverUnreachable)),
        ])) {
            DownloadQueueFeature()
        },
        close: {}
    )
}

#Preview("Empty") {
    DownloadQueueView(
        store: Store(initialState: DownloadQueueFeature.State.preview([DownloadQueueFeature.DownloadJob]())) {
            DownloadQueueFeature()
        },
        close: {}
    )
}
