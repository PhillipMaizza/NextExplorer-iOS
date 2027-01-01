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
        case .uploads: IconKit.uploadFill
        case .downloads: IconKit.downloadFill
        }
    }

    public var cancelTitle: String {
        switch self {
        case .uploads: L10n.Uploads.cancelAll
        case .downloads: L10n.DownloadQueue.cancelAll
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
            icon: icon,
            transfer: .init(
                .init(fraction: nil, fileName: nil, timeLeft: nil, hasFailures: true),
                phase: .finished,
                cancelTitle: L10n.Common.clear,
                cancel: clear
            ),
            action: (L10n.Common.retry, retry)
        )
    }
}
