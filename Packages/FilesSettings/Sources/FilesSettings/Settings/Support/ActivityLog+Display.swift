import CoreModels
import DesignSystem
import Localization
import SwiftUI

extension ActivityOutcome {
    var title: String {
        switch self {
        case .ok: L10n.ActivityLog.outcomeOk
        case .refused: L10n.ActivityLog.outcomeRefused
        }
    }

    var chipTone: DSChip.Tone {
        switch self {
        case .ok: .green
        case .refused: .red
        }
    }
}

extension ActivityOutcome? {
    var filterTitle: String {
        switch self {
        case .none: L10n.ActivityLog.anyOutcome
        case let .some(outcome): outcome.title
        }
    }
}

extension ActivityLogFeature.RefreshPhase {
    var isCompact: Bool {
        self != .idle
    }

    var foreground: Color {
        self == .done ? .white : .regularChromeText
    }

    var fill: Color {
        self == .done ? .positive : .regularButtonRaised
    }

    var horizontalPadding: CGFloat {
        isCompact ? .zero : .space12
    }

    var labelOpacity: Double {
        isCompact ? 0 : 1
    }
}

extension ActivityEvent {
    var timeColumnLine: String {
        guard let date else { return "" }
        return Calendar.current.isDateInToday(date)
            ? date.formatted(date: .omitted, time: .shortened)
            : date.formatted(Date.FormatStyle.dateTime.day().month(.abbreviated).hour().minute())
    }
}
