import CoreModels
import Foundation
import Localization

public enum SettingsUnit: Sendable {
    case days
    case hours
    case minutes
    case percent
    case megabytes
    case gigabytes
    case pixels

    public static let pluralSample = 5

    public func text(for value: Int = pluralSample, locale: Locale) -> String {
        switch self {
        case .days: Self.word(DateComponents(day: value), .day, locale)
        case .hours: Self.word(DateComponents(hour: value), .hour, locale)
        case .minutes: Self.word(DateComponents(minute: value), .minute, locale)
        case .percent: "%"
        case .megabytes: "MB"
        case .gigabytes: "GB"
        case .pixels: "px"
        }
    }

    public func labelled(_ title: String, locale: Locale) -> String {
        "\(title) (\(text(locale: locale)))"
    }

    public static func amount(_ value: Int, _ unit: SettingsUnit?, locale: Locale) -> String {
        guard let unit else { return String(value) }
        return "\(value) \(unit.text(for: value, locale: locale))"
    }

    public static func limits(_ range: ClosedRange<Int>, _ unit: SettingsUnit?, locale: Locale) -> String {
        L10n.Common.valueRange(String(range.lowerBound), amount(range.upperBound, unit, locale: locale))
    }

    private static func word(_ amount: DateComponents, _ unit: NSCalendar.Unit, _ locale: Locale) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        let formatter = DateComponentsFormatter()
        formatter.calendar = calendar
        formatter.allowedUnits = unit
        formatter.unitsStyle = .full
        return String((formatter.string(from: amount) ?? "").drop { !$0.isLetter })
    }
}
