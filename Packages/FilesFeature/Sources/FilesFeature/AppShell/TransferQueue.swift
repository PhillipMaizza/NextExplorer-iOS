import DesignSystem
import Localization
import SwiftUI

enum TransferQueue: String {
    case uploads
    case downloads

    var icon: Image {
        switch self {
        case .uploads: IconKit.uploadFill
        case .downloads: IconKit.downloadFill
        }
    }

    var cancelTitle: String {
        switch self {
        case .uploads: L10n.Uploads.cancelAll
        case .downloads: L10n.DownloadQueue.cancelAll
        }
    }
}
