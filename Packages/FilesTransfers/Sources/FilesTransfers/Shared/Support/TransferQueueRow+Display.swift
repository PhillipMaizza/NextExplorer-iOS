import DesignSystem
import FilesSupport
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
        case .cancel, .clear: IconKit.close
        case .retry: IconKit.retryCircleFill
        }
    }

    var macTint: Color {
        switch self {
        case .cancel, .clear: Color.secondaryDS
        case .retry: Color.accent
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

    var isPending: Bool {
        switch self {
        case .waiting, .running: true
        case .done, .failed, .blocked, .rejected: false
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
        case .failed, .rejected: TransferStatusBadge(icon: IconKit.errorFill, tint: Color.negativeText, label: nil)
        case .blocked: TransferStatusBadge(icon: IconKit.errorFill, tint: Color.accentText, label: nil)
        case .waiting, .running: nil
        }
    }

    var macActions: [TransferRowAction] {
        switch self {
        case .waiting, .running: [.cancel]
        case .done, .rejected: [.clear]
        case .failed, .blocked: [.retry, .clear]
        }
    }

    var phoneAction: TransferRowAction? {
        switch self {
        case .waiting, .running: .cancel
        case .done: nil
        case .rejected, .blocked(_, .fixCertificate): .clear
        case .failed, .blocked: .retry
        }
    }

    var phoneControlIcon: Image {
        switch self {
        case .waiting, .running, .rejected: IconKit.closeCircle
        case .done: IconKit.checkmarkCircleFill
        case .failed, .blocked: IconKit.retry
        }
    }

    var phoneControlTint: Color {
        switch self {
        case .waiting, .running, .rejected: Color.secondaryDS
        case .done: Color.positive
        case .failed, .blocked: Color.accent
        }
    }

    var captionText: String? {
        switch self {
        case .waiting: L10n.Uploads.statusWaiting
        case let .done(text), let .failed(text), let .blocked(text, _), let .rejected(text): text
        case .running: nil
        }
    }
}

struct TransferQueueNote: Hashable {
    let message: String
    let remedy: TransferRemedy
}

extension [TransferQueueRow] {
    var notes: [TransferQueueNote] {
        compactMap(\.note).reduce(into: []) { notes, note in
            if !notes.contains(note) {
                notes.append(note)
            }
        }
    }
}

extension TransferQueueRow {
    var note: TransferQueueNote? {
        guard case let .blocked(message, remedy) = status, remedy.isExplainedAboveTheQueue else { return nil }
        return TransferQueueNote(message: message, remedy: remedy)
    }

    func shownCaption(in queue: TransferQueue) -> String? {
        note == nil ? phoneCaption : queue.failedText
    }

    var spokenStatus: String {
        guard case let .running(progress, detail) = status else { return phoneCaption ?? "" }
        return detail ?? progress?.formatted(.percent.precision(.fractionLength(0))) ?? L10n.Common.loading
    }

    var phoneCaption: String? {
        guard let caption = status.captionText, status.isWaiting, let subtitle else { return status.captionText }
        return caption + InspectorMetrics.separator + subtitle
    }
}
