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

struct ActivityDay: Equatable, Identifiable {
    let day: Date?
    let events: [ActivityEvent]

    var id: Date? {
        day
    }

    var title: String? {
        day?.formatted(date: .abbreviated, time: .omitted)
    }
}

extension ActivityLogFeature.State {
    var eventDays: [ActivityDay] {
        let calendar = Calendar.current
        return Dictionary(grouping: events) { $0.date.map(calendar.startOfDay(for:)) }
            .map(ActivityDay.init)
            .sorted { ($0.day ?? .distantPast) > ($1.day ?? .distantPast) }
    }
}

extension ActivityEvent {
    var timeLine: String? {
        date?.formatted(date: .omitted, time: .shortened)
    }

    var timeColumnLine: String {
        guard let date, let timeLine else { return "" }
        return Calendar.current.isDateInToday(date)
            ? timeLine
            : date.formatted(Date.FormatStyle.dateTime.day().month(.abbreviated).hour().minute())
    }
}
