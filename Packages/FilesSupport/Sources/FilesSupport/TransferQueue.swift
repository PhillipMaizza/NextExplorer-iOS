import DesignSystem
import Localization
import SwiftUI

public enum TransferQueue: String, CaseIterable, Equatable, Sendable, Identifiable {
    public var id: String {
        rawValue
    }

    case uploads
    case downloads

    public var icon: Image {
        switch self {
        case .uploads: IconKit.upload
        case .downloads: IconKit.download
        }
    }

    public var cancelTitle: String {
        switch self {
        case .uploads: L10n.Uploads.cancelAll
        case .downloads: L10n.DownloadQueue.cancelAll
        }
    }

    public var cancelQuestion: String {
        switch self {
        case .uploads: L10n.Transfers.cancelUploadsQuestion
        case .downloads: L10n.Transfers.cancelDownloadsQuestion
        }
    }

    public func problemsTitle(_ count: Int) -> String {
        switch self {
        case .uploads: L10n.Transfers.uploadProblems(count)
        case .downloads: L10n.Transfers.downloadProblems(count)
        }
    }

    public var failedText: String {
        switch self {
        case .uploads: L10n.Uploads.failedGeneric
        case .downloads: L10n.DownloadQueue.failedGeneric
        }
    }

    public func finishedToast(
        _ title: String,
        clear: @escaping () -> Void,
        retry: @escaping () -> Void
    ) -> DSToastMessage {
        .transfer(
            title,
            id: rawValue,
            icon: IconKit.errorFill,
            tint: .negative,
            transfer: .init(
                .init(fraction: nil, fileName: nil, timeLeft: nil),
                phase: .finished,
                cancelTitle: L10n.Common.clear,
                cancel: clear
            ),
            action: (L10n.Common.retry, retry)
        )
    }
}
