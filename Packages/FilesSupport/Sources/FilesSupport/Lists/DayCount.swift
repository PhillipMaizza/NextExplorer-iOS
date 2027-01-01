import Foundation
import Localization
import NXTFoundation

public enum DayCount {
    public static func text(_ days: Int) -> String {
        Duration.seconds(Double(days) * .day)
            .formatted(.units(allowed: [.days], width: .wide).locale(LocalizationOverride.locale))
    }
}
