import Foundation
import Synchronization

/// Reads and writes the ISO 8601 timestamps the server sends, with or without fractional seconds. The
/// formatters are built once because rows ask for a date on every render.
public enum ServerTimestamp {
    private static let withFraction: Mutex<ISO8601DateFormatter> = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return Mutex(formatter)
    }()

    private static let plain: Mutex<ISO8601DateFormatter> = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return Mutex(formatter)
    }()

    public static func date(from text: String) -> Date? {
        serverDate(from: text) ?? formatterDate(from: text)
    }

    private static func serverDate(from text: String) -> Date? {
        guard text.utf8.last == UInt8(ascii: "Z"), !text.contains(Constants.leapSecond) else { return nil }
        switch text.utf8.count {
        case Constants.fractionLength:
            guard let date = try? Constants.fractionStyle.parse(text) else { return nil }
            let milliseconds = (date.timeIntervalSince1970 * 1000).rounded()
            return Date(
                timeIntervalSinceReferenceDate: milliseconds / 1000 - Date.timeIntervalBetween1970AndReferenceDate
            )
        case Constants.wholeSecondLength:
            return try? Constants.wholeSecondStyle.parse(text)
        default:
            return nil
        }
    }

    private static func formatterDate(from text: String) -> Date? {
        withFraction.withLock { $0.date(from: text) } ?? plain.withLock { $0.date(from: text) }
    }

    /// `date` written as the server writes it, with fractional seconds.
    public static func string(from date: Date) -> String {
        withFraction.withLock { $0.string(from: date) }
    }

    /// `date` in whole seconds, for the fields the server reads without a fraction.
    public static func wholeSecondString(from date: Date) -> String {
        plain.withLock { $0.string(from: date) }
    }

    private enum Constants {
        static let leapSecond = ":60"
        static let fractionLength = "2026-11-11T07:00:00.250Z".utf8.count
        static let wholeSecondLength = "2026-11-11T07:00:00Z".utf8.count
        static let fractionStyle = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
        static let wholeSecondStyle = Date.ISO8601FormatStyle()
    }
}
