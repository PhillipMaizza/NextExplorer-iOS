import Foundation
import Localization
import NXTFoundation

public enum ElapsedTime {
    public static func text(since date: Date, now: Date = .now) -> String {
        Duration.seconds(max(now.timeIntervalSince(date), .minute))
            .formatted(
                .units(allowed: [.days, .hours, .minutes], width: .abbreviated, maximumUnitCount: 1)
                    .locale(LocalizationOverride.locale)
            )
    }
}

public enum DayCount {
    public static func text(_ days: Int) -> String {
        Duration.seconds(Double(days) * .day)
            .formatted(.units(allowed: [.days], width: .wide).locale(LocalizationOverride.locale))
    }
}
