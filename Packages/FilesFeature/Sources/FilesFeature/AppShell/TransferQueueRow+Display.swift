import DesignSystem
import Localization
import SwiftUI

enum TransferRowAction: Hashable {
    case cancel
    case retry
    case clear

    var label: String {
        switch self {
        case .cancel: L10n.Common.cancel
        case .retry: L10n.Common.retry
        case .clear: L10n.Common.clear
        }
    }

    var macIcon: Image {
        switch self {
        case .cancel: IconKit.close
        case .retry: IconKit.retryCircleFill
        case .clear: IconKit.closeCircle
        }
    }

    var macTint: Color {
        switch self {
        case .cancel, .clear: Color.secondaryDS
        case .retry: Color.accentText
        }
    }
}

struct TransferStatusBadge {
    let icon: Image
    let tint: Color
    let label: String?
}

extension TransferQueueRow.Status {
    var isWaiting: Bool {
        if case .waiting = self {
            true
        } else {
            false
        }
    }

    var nameTint: Color {
        isWaiting ? Color.secondaryDS : Color.primaryDS
    }

    var badge: TransferStatusBadge? {
        switch self {
        case .done: TransferStatusBadge(
                icon: IconKit.checkmarkCircleFill,
                tint: Color.positiveText,
                label: L10n.Common.done
            )
        case .failed: TransferStatusBadge(icon: IconKit.errorFill, tint: Color.negativeText, label: nil)
        case .waiting, .running: nil
        }
    }

    var macActions: [TransferRowAction] {
        switch self {
        case .waiting, .running: [.cancel]
        case .done: [.clear]
        case .failed: [.retry, .clear]
        }
    }

    var phoneAction: TransferRowAction? {
        switch self {
        case .waiting, .running: .cancel
        case .done: nil
        case .failed: .retry
        }
    }

    var phoneControlIcon: Image {
        switch self {
        case .waiting, .running: IconKit.closeCircle
        case .done: IconKit.checkmarkCircleFill
        case .failed: IconKit.retry
        }
    }

    var phoneControlTint: Color {
        switch self {
        case .waiting, .running: Color.secondaryDS
        case .done: Color.positive
        case .failed: Color.accent
        }
    }

    var captionText: String? {
        switch self {
        case .waiting: L10n.Uploads.statusWaiting
        case let .done(text), let .failed(text): text
        case .running: nil
        }
    }
}
