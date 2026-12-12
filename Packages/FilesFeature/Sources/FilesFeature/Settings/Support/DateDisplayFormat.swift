import Foundation
import Localization

/// User facing date formatting choice, persisted locally (`AppStorageKeys.dateDisplayFormat`)
/// rather than through `UserPreferences`/`GET|PATCH /api/settings`: purely a client display
/// preference the real server has no concept of, same as `browseViewMode`.
public enum DateDisplayFormat: String, CaseIterable, Identifiable, Sendable {
    case system
    case slashMonthDayYear
    case slashDayMonthYear
    case dashYearMonthDay
    case dashDayMonthYear
    case dashMonthDayYear
    case dotDayMonthYear
    case abbreviatedMonthDayYear
    case dayAbbreviatedMonthYear

    public var id: String {
        rawValue
    }

    public var title: String {
        switch self {
        case .system: L10n.DateFormat.automatic
        case .slashMonthDayYear: "MM/DD/YYYY"
        case .slashDayMonthYear: "DD/MM/YYYY"
        case .dashYearMonthDay: "YYYY-MM-DD"
        case .dashDayMonthYear: "DD-MM-YYYY"
        case .dashMonthDayYear: "MM-DD-YYYY"
        case .dotDayMonthYear: "DD.MM.YYYY"
        case .abbreviatedMonthDayYear: "MMM D, YYYY"
        case .dayAbbreviatedMonthYear: "D MMM YYYY"
        }
    }

    /// Today, rendered in this format: shown as a subtitle in the picker so the user sees
    /// what the abbreviated pattern actually looks like before picking it.
    public func example(includeTime: Bool = false) -> String {
        string(from: Date(), includeTime: includeTime)
    }

    /// Every case but `.system` is a fixed literal pattern by design: the whole point of
    /// picking one is to *not* follow the device's locale.
    public func string(from date: Date, includeTime: Bool = false) -> String {
        let dateText = dateText(from: date)
        guard includeTime else { return dateText }
        return "\(dateText), \(Self.timeText(from: date))"
    }

    public func tableString(from date: Date, now: Date, calendar: Calendar = .current) -> String {
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now) ?? now
        let day: String
        if calendar.isDate(date, inSameDayAs: now) {
            day = L10n.Browse.today
        } else if calendar.isDate(date, inSameDayAs: yesterday) {
            day = L10n.Browse.yesterday
        } else {
            return string(from: date)
        }
        return "\(day), \(Self.timeText(from: date))"
    }

    private func dateText(from date: Date) -> String {
        guard let format = literalFormat else { return Self.systemFormatter.string(from: date) }
        return date.formatted(
            Date.VerbatimFormatStyle(
                format: format, locale: .current, timeZone: .autoupdatingCurrent, calendar: .autoupdatingCurrent
            )
        )
    }

    private var literalFormat: Date.FormatString? {
        switch self {
        case .system: nil
        case .slashMonthDayYear: "\(month: .twoDigits)/\(day: .twoDigits)/\(year: .padded(4))"
        case .slashDayMonthYear: "\(day: .twoDigits)/\(month: .twoDigits)/\(year: .padded(4))"
        case .dashYearMonthDay: "\(year: .padded(4))-\(month: .twoDigits)-\(day: .twoDigits)"
        case .dashDayMonthYear: "\(day: .twoDigits)-\(month: .twoDigits)-\(year: .padded(4))"
        case .dashMonthDayYear: "\(month: .twoDigits)-\(day: .twoDigits)-\(year: .padded(4))"
        case .dotDayMonthYear: "\(day: .twoDigits).\(month: .twoDigits).\(year: .padded(4))"
        case .abbreviatedMonthDayYear: "\(month: .abbreviated) \(day: .defaultDigits), \(year: .padded(4))"
        case .dayAbbreviatedMonthYear: "\(day: .defaultDigits) \(month: .abbreviated) \(year: .padded(4))"
        }
    }

    private static func timeText(from date: Date) -> String {
        date.formatted(.dateTime.hour().minute())
    }

    /// The device's own medium date: no format style prints it the same in every language (German and
    /// Japanese differ), so this one keeps a `DateFormatter`, which is safe to share for formatting.
    private nonisolated(unsafe) static let systemFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter
    }()
}
