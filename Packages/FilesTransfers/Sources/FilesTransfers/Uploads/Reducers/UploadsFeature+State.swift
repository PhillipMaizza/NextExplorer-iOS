import ComposableArchitecture
import FilesClient
import FilesSupport
import Foundation
import Localization

public extension UploadsFeature.State {
    var barTitle: String {
        if remainingCount <= 1, let name = currentJob?.upload.fileName {
            return L10n.Uploads.barTitleOne(name)
        }
        return L10n.Uploads.barTitleMany(remainingCount)
    }

    func barDetail(locale: Locale) -> String? {
        guard let job = currentJob else { return nil }
        guard remainingCount <= 1 else { return job.upload.fileName }
        return job.upload.size.map {
            DownloadProgressText.progress(received: Int64(Double($0) * job.progress), total: $0, locale: locale)
        }
    }

    var overallProgress: Double? {
        guard !jobs.isEmpty else { return nil }
        let inFlight = jobs.filter { $0.status == .running }.map(\.progress).reduce(0, +)
        return (Double(completedCount) + inFlight) / Double(jobs.count)
    }

    func queueTotal(locale: Locale) -> TransferQueueTotal? {
        let sizes = jobs.map { job -> (received: Int64, total: Int64) in
            let total = job.upload.size ?? 0
            return (job.status == .completed ? total : Int64(Double(total) * job.progress), total)
        }
        return DownloadProgressText.queueTotal(
            received: sizes.reduce(0) { $0 + $1.received },
            total: sizes.reduce(0) { $0 + $1.total },
            secondsLeft: estimatedSecondsRemaining,
            locale: locale
        )
    }

    var estimatedSecondsRemaining: Double? {
        guard let current = currentJob, let fileSeconds = current.estimatedSecondsRemaining,
              let rate = current.fractionPerSecond else { return nil }
        let queued = jobs.count { $0.status == .queued }
        return fileSeconds + Double(queued) / rate
    }
}
