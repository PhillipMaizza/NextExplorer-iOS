import CoreModels
import Foundation

enum SettingsUnit {
    case days
    case hours
    case minutes
    case percent
    case gigabytes
    case pixels

    private static let pluralSample = 5

    func text(for value: Int = pluralSample, locale: Locale) -> String {
        switch self {
        case .days: Self.word(DateComponents(day: value), .day, locale)
        case .hours: Self.word(DateComponents(hour: value), .hour, locale)
        case .minutes: Self.word(DateComponents(minute: value), .minute, locale)
        case .percent: "%"
        case .gigabytes: "GB"
        case .pixels: "px"
        }
    }

    func labelled(_ title: String, locale: Locale) -> String {
        "\(title) (\(text(locale: locale)))"
    }

    private static func word(_ amount: DateComponents, _ unit: NSCalendar.Unit, _ locale: Locale) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        let formatter = DateComponentsFormatter()
        formatter.calendar = calendar
        formatter.allowedUnits = unit
        formatter.unitsStyle = .full
        return (formatter.string(from: amount) ?? "").filter { !$0.isNumber }.trimmed
    }
}
