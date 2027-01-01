import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Foundation
import Localization
import NetworkClient

public extension DownloadQueueFeature.State {
    var barTitle: String {
        if remainingCount <= 1, let name = currentJob?.fileName {
            return L10n.DownloadQueue.barTitleOne(name)
        }
        return L10n.DownloadQueue.barTitleMany(remainingCount)
    }

    func barDetail(locale: Locale) -> String? {
        guard let job = currentJob else { return nil }
        guard remainingCount <= 1 else { return job.fileName }
        return job.expectedBytes.map {
            DownloadProgressText.progress(received: job.receivedBytes, total: $0, locale: locale)
        } ?? DownloadProgressText.bytes(job.receivedBytes, locale: locale)
    }

    var overallProgress: Double? {
        guard !jobs.isEmpty else { return nil }
        return (Double(completedCount) + (currentJob?.progress ?? .zero)) / Double(jobs.count)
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

    func queueTotal(locale: Locale) -> TransferQueueTotal? {
        let sizes = jobs.map { job -> (received: Int64, total: Int64) in
            let total = job.expectedBytes ?? (job.item.isDirectory ? 0 : job.item.size)
            return (job.status == .completed ? total : job.receivedBytes, total)
        }
        return DownloadProgressText.queueTotal(
            received: sizes.reduce(0) { $0 + $1.received },
            total: sizes.reduce(0) { $0 + $1.total },
            secondsLeft: currentJob?.estimatedSecondsRemaining,
            locale: locale
        )
    }

    func queueSummary(locale: Locale) -> TransferQueueSummary {
        TransferQueueSummary(
            done: L10n.DownloadQueue.summary(completedCount, jobs.count),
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
