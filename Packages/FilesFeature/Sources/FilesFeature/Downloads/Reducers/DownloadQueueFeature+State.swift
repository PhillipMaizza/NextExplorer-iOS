import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Foundation
import Localization
import NetworkClient

extension DownloadQueueFeature.State {
    public var isActive: Bool {
        jobs.contains { !$0.status.isTerminal }
    }

    public var failedCount: Int {
        jobs.filter(\.status.isFailed).count
    }

    public var isBarVisible: Bool {
        isActive || failedCount > 0
    }

    var currentJob: DownloadQueueFeature.DownloadJob? {
        jobs.first { $0.status == .downloading }
    }

    var hasClearableJobs: Bool {
        jobs.contains { $0.status.isTerminal }
    }

    var hasCompletedJobs: Bool {
        jobs.contains { $0.status == .completed }
    }

    var remainingCount: Int {
        jobs.filter { !$0.status.isTerminal }.count
    }

    var savedCount: Int {
        jobs.filter { $0.status == .completed }.count
    }

    var barTitle: String {
        if remainingCount <= 1, let name = currentJob?.fileName {
            return L10n.DownloadQueue.barTitleOne(name)
        }
        return L10n.DownloadQueue.barTitleMany(remainingCount)
    }

    var overallProgress: Double? {
        guard !jobs.isEmpty else { return nil }
        return (Double(savedCount) + (currentJob?.progress ?? .zero)) / Double(jobs.count)
    }

    var lastSavedURL: URL? {
        jobs.last { $0.status == .completed && $0.savedURL != nil }?.savedURL
    }
}

extension DownloadQueueFeature.State {
    func queueRows(locale: Locale) -> [TransferQueueRow] {
        jobs.map { job in
            TransferQueueRow(
                id: job.id,
                name: job.fileName,
                status: job.transferStatus(
                    detail: DownloadProgressText.detail(for: job, locale: locale),
                    savedLabel: Self.savedLabel(job, locale: locale)
                ),
                subtitle: DownloadProgressText.size(of: job, locale: locale)
            )
        }
    }

    func queueSummary(locale: Locale) -> TransferQueueSummary {
        TransferQueueSummary(
            done: L10n.DownloadQueue.summary(savedCount, jobs.count),
            failure: failedCount > 0 ? TransferFailureText.downloads(failedCount) : nil,
            timeLeft: DownloadProgressText.timeLeft(currentJob?.estimatedSecondsRemaining, locale: locale)
        )
    }

    static func savedLabel(_ job: DownloadQueueFeature.DownloadJob, locale: Locale) -> String {
        guard job.receivedBytes > 0 else { return L10n.DownloadQueue.statusSaved }
        return L10n.DownloadQueue.statusSaved + InspectorMetrics.separator + DownloadProgressText.bytes(
            job.receivedBytes,
            locale: locale
        )
    }
}
