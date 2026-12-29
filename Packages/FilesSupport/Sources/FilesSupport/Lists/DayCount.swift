import Foundation
import Localization
import NXTFoundation

public enum ElapsedTime {
    public static func text(since date: Date, now: Date = .now) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        formatter.locale = LocalizationOverride.locale
        return formatter.localizedString(from: elapsed(max(now.timeIntervalSince(date), .minute)))
    }

    private static func elapsed(_ seconds: TimeInterval) -> DateComponents {
        if seconds >= .day {
            DateComponents(day: -Int(seconds / .day))
        } else if seconds >= .hour {
            DateComponents(hour: -Int(seconds / .hour))
        } else {
            DateComponents(minute: -Int(seconds / .minute))
        }
    }
}

public enum DayCount {
    public static func text(_ days: Int) -> String {
        Duration.seconds(Double(days) * .day)
            .formatted(.units(allowed: [.days], width: .wide).locale(LocalizationOverride.locale))
    }
}
