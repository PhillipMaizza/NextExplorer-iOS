import Foundation
import Localization

public enum DownloadProgressText {
    public static func timeLeft(_ seconds: Double?, locale: Locale) -> String? {
        seconds.map { L10n.DownloadQueue.timeLeft(duration($0, locale: locale)) }
    }

    public static func bytes(_ count: Int64, locale: Locale) -> String {
        count.formatted(.byteCount(style: .file).locale(locale))
    }

    public static func duration(_ seconds: Double, locale: Locale) -> String {
        let rounded = Duration.seconds(max(Int(seconds.rounded(.up)), 1))
        return rounded
            .formatted(
                .units(allowed: [.hours, .minutes, .seconds], width: .narrow, maximumUnitCount: 2)
                    .locale(locale)
            )
    }
}
