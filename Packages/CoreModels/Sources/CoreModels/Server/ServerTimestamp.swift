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
}
