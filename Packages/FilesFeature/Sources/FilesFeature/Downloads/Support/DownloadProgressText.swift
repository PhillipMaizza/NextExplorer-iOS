import DesignSystem
import FilesSupport
import Foundation
import Localization

/// The "412 MB of 1.6 GB · 2 min left" line under a running download. Without a total (a folder
/// zip streamed on the fly) it is just the byte count; the estimate appears once a rate settles.
extension DownloadProgressText {
    static func detail(for job: DownloadQueueFeature.DownloadJob, locale: Locale) -> String? {
        guard job.status == .running, job.receivedBytes > 0 || job.expectedBytes != nil else { return nil }
        let received = bytes(job.receivedBytes, locale: locale)
        guard let expected = job.expectedBytes else { return received }
        var parts = [L10n.DownloadQueue.bytesOf(received, bytes(expected, locale: locale))]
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

enum TransferFailureText {
    static func uploads(_ count: Int) -> String {
        count == 1 ? L10n.Uploads.barFailedOne : L10n.Uploads.barFailedMany(count)
    }

    static func downloads(_ count: Int) -> String {
        count == 1 ? L10n.DownloadQueue.barFailedOne : L10n.DownloadQueue.barFailedMany(count)
    }
}
