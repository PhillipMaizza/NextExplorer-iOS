import DesignSystem
import Foundation
import Localization

public enum DownloadProgressText {
    public static func timeLeft(_ seconds: Double?, locale: Locale) -> String? {
        seconds.map { L10n.DownloadQueue.timeLeft(duration($0, locale: locale)) }
    }

    public static func queueLine(received: Int64, total: Int64, secondsLeft: Double?, locale: Locale) -> String? {
        guard total > 0 else { return nil }
        let parts = [
            L10n.DownloadQueue.bytesOf(bytes(received, locale: locale), bytes(total, locale: locale)),
            timeLeft(secondsLeft, locale: locale),
        ]
        return parts.compactMap { $0 }.joined(separator: InspectorMetrics.separator)
    }

    public static func bytes(_ count: Int64, locale: Locale) -> String {
        count.formatted(.byteCount(style: .file, spellsOutZero: false).locale(locale)).replacing("kB", with: "KB")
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
