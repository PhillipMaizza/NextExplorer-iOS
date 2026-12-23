import DesignSystem
import Foundation
import Localization

public struct TransferQueueTotal: Equatable, Sendable {
    public let text: String
    public let fraction: Double

    public init(text: String, fraction: Double) {
        self.text = text
        self.fraction = fraction
    }
}

public enum DownloadProgressText {
    public static func timeLeft(_ seconds: Double?, locale: Locale) -> String? {
        seconds.map { L10n.DownloadQueue.timeLeft(duration($0, locale: locale)) }
    }

    public static func queueTotal(
        received: Int64,
        total: Int64,
        secondsLeft: Double?,
        locale: Locale
    ) -> TransferQueueTotal? {
        guard total > 0 else { return nil }
        let parts = [
            progress(received: received, total: total, locale: locale),
            timeLeft(secondsLeft, locale: locale),
        ]
        return TransferQueueTotal(
            text: parts.compactMap { $0 }.joined(separator: InspectorMetrics.separator),
            fraction: Double(received) / Double(total)
        )
    }

    public static func progress(received: Int64, total: Int64, locale: Locale) -> String {
        let unit = unitExponent(total)
        guard unitExponent(received) == unit else {
            return L10n.DownloadQueue.bytesOf(bytes(received, locale: locale), bytes(total, locale: locale))
        }
        let amount = (Double(received) / pow(Constants.unitStep, Double(unit))).formatted(
            .number.precision(.fractionLength(0 ... max(unit - 1, 0))).locale(locale)
        )
        return L10n.DownloadQueue.bytesOf(amount, bytes(total, locale: locale))
    }

    private enum Constants {
        static let durationUnits = 2
        static let unitStep = 1000.0
    }

    private static func unitExponent(_ count: Int64) -> Int {
        guard count >= Int64(Constants.unitStep) else { return 1 }
        return Int(log(Double(count)) / log(Constants.unitStep) + 1e-9)
    }

    public static func bytes(_ count: Int64, locale: Locale) -> String {
        count.formatted(.byteCount(style: .file, spellsOutZero: false).locale(locale)).replacing("kB", with: "KB")
    }

    public static func duration(_ seconds: Double, locale: Locale) -> String {
        let rounded = Duration.seconds(max(Int(seconds.rounded(.up)), 1))
        return rounded
            .formatted(
                .units(allowed: [.hours, .minutes, .seconds], width: .narrow, maximumUnitCount: Constants.durationUnits)
                    .locale(locale)
            )
    }
}
