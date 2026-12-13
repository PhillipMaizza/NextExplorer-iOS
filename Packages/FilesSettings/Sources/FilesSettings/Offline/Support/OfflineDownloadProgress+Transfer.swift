import FilesSupport
import Localization

public extension OfflineDownloadProgress {
    func transferStatus(timeLeft: String?) -> TransferQueueRow.Status {
        switch phase {
        case let .failed(message): .failed(message)
        case .downloading: .running(progress: fractionComplete, detail: timeLeft)
        case .preparing: .running(progress: nil, detail: nil)
        case .idle, .completed, .waitingForNetwork: .waiting
        }
    }

    var summaryText: String {
        switch phase {
        case .downloading: L10n.Offline.progressCount(currentFileNumber, filesTotal)
        case .preparing: L10n.Offline.preparing
        case .idle, .completed, .waitingForNetwork, .failed: ""
        }
    }

    var rowSubtitle: String? {
        phase == .downloading ? L10n.Offline.progressCount(currentFileNumber, filesTotal) : nil
    }

    var barTitle: String {
        phase == .downloading && !currentName.isEmpty
            ? L10n.Offline.downloadingName(currentName)
            : L10n.Offline.preparing
    }

    /// `nil` while the run prepares, so the bar shows an indeterminate progress.
    var barProgress: Double? {
        phase == .downloading ? fractionComplete : nil
    }
}
