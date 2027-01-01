import DesignSystem
import FilesSupport
import Foundation
import Localization

/// The "412 MB of 1.6 GB · 2 min left" line under a running download. Without a total (a folder
/// zip streamed on the fly) it is just the byte count; the estimate appears once a rate settles.
extension DownloadProgressText {
    public static func detail(for job: DownloadQueueFeature.DownloadJob, locale: Locale) -> String? {
        let listedSize = job.item.isDirectory || job.item.size == 0 ? nil : job.item.size
        let size = job.expectedBytes ?? listedSize
        guard job.status == .running, job.receivedBytes > 0 || size != nil else { return nil }
        guard let expected = size else { return bytes(job.receivedBytes, locale: locale) }
        var parts = [progress(received: job.receivedBytes, total: expected, locale: locale)]
        if let seconds = job.estimatedSecondsRemaining {
            parts.append(L10n.DownloadQueue.timeLeft(duration(seconds, locale: locale)))
        }
        return parts.joined(separator: InspectorMetrics.separator)
    }

    static func size(of job: DownloadQueueFeature.DownloadJob, locale: Locale) -> String? {
        guard !job.item.isDirectory, job.item.size > 0 else { return nil }
        return bytes(job.item.size, locale: locale)
    }
}
