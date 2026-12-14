import CoreModels
import Foundation

public extension TrashSettingsFeature {
    struct TrashDraft: Equatable, Sendable {
        var isEnabled: Bool
        var retentionText: String
        var maxPercentText: String
        var maxSizeText: String
        private let originalMaxBytes: Int?

        init(_ settings: TrashSettings = TrashSettings()) {
            originalMaxBytes = settings.maxBytes
            isEnabled = settings.isEnabled
            retentionText = String(settings.retentionDays)
            maxPercentText = String(settings.maxPercent)
            maxSizeText = settings.maxSizeGiBText
        }

        var parsed: TrashSettings? {
            guard let retention = Int(retentionText), TrashSettings.retentionRange.contains(retention),
                  let percent = Int(maxPercentText), TrashSettings.maxPercentRange.contains(percent)
            else { return nil }
            let maxBytes: Int?
            if maxSizeText == TrashSettings(maxBytes: originalMaxBytes).maxSizeGiBText {
                maxBytes = originalMaxBytes
            } else if let typed = TrashSettings.maxBytes(fromGiBText: maxSizeText) {
                maxBytes = typed
            } else {
                return nil
            }
            return TrashSettings(
                isEnabled: isEnabled,
                retentionDays: retention,
                maxPercent: percent,
                maxBytes: maxBytes
            )
        }
    }

    struct VersionsDraft: Equatable, Sendable {
        var isEnabled: Bool
        var keepAllHoursText: String
        var hourlyDaysText: String
        var dailyDaysText: String
        var maxPerFileText: String
        var checkpointMinutesText: String

        init(_ settings: VersionsSettings = VersionsSettings()) {
            isEnabled = settings.isEnabled
            keepAllHoursText = String(settings.keepAllHours)
            hourlyDaysText = String(settings.hourlyDays)
            dailyDaysText = String(settings.dailyDays)
            maxPerFileText = String(settings.maxPerFile)
            checkpointMinutesText = String(settings.sessionCheckpointMinutes)
        }

        mutating func keepDigitsOnly() {
            keepAllHoursText = keepAllHoursText.filter(\.isASCIIDigit)
            hourlyDaysText = hourlyDaysText.filter(\.isASCIIDigit)
            dailyDaysText = dailyDaysText.filter(\.isASCIIDigit)
            maxPerFileText = maxPerFileText.filter(\.isASCIIDigit)
            checkpointMinutesText = checkpointMinutesText.filter(\.isASCIIDigit)
        }

        var parsed: VersionsSettings? {
            guard let keepAll = Int(keepAllHoursText), VersionsSettings.keepAllHoursRange.contains(keepAll),
                  let hourly = Int(hourlyDaysText), VersionsSettings.hourlyDaysRange.contains(hourly),
                  let daily = Int(dailyDaysText), VersionsSettings.dailyDaysRange.contains(daily),
                  let perFile = Int(maxPerFileText), VersionsSettings.maxPerFileRange.contains(perFile),
                  let checkpoint = Int(checkpointMinutesText),
                  VersionsSettings.sessionCheckpointMinutesRange.contains(checkpoint)
            else { return nil }
            let tieredHourly = VersionsSettings.hourlyDays(hourly, keepAllHours: keepAll)
            return VersionsSettings(
                isEnabled: isEnabled,
                keepAllHours: keepAll,
                hourlyDays: tieredHourly,
                dailyDays: max(daily, tieredHourly),
                maxPerFile: perFile,
                sessionCheckpointMinutes: checkpoint
            )
        }
    }

    enum VersionField: Equatable, Sendable {
        case keepAllHours, hourlyDays, dailyDays, maxPerFile, checkpointMinutes
    }

    struct SavedSettings: Equatable, Sendable {
        var trash: TrashSettings?
        var versions: VersionsSettings?
    }
}
