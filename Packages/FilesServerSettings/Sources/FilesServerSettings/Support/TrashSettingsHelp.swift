import CoreModels
import FilesSupport
import Localization

enum TrashSettingsHelp {
    static var overview: String {
        paragraphs([L10n.TrashSettings.subtitle, L10n.TrashSettings.zonesSubtitle])
    }

    static var trash: String {
        let defaults = TrashSettings()
        return paragraphs([
            L10n.TrashSettings.enabledHelp,
            entry(L10n.TrashSettings.retention, L10n.TrashSettings.retentionHelp, defaultValue: defaults.retentionDays),
            entry(L10n.TrashSettings.maxPercent, L10n.TrashSettings.maxPercentHelp, defaultValue: defaults.maxPercent),
            entry(L10n.TrashSettings.maxSize, L10n.TrashSettings.maxSizeHelp),
            L10n.TrashSettings.environmentNote,
        ])
    }

    static var versions: String {
        let defaults = VersionsSettings()
        return paragraphs([
            L10n.TrashSettings.versionsSubtitle,
            L10n.TrashSettings.versionsEnabledHelp,
            L10n.TrashSettings.tiersHelp,
            L10n.TrashSettings.sharedSpace,
            entry(L10n.TrashSettings.keepAllHours, defaultValue: defaults.keepAllHours),
            entry(L10n.TrashSettings.hourlyDays, defaultValue: defaults.hourlyDays),
            entry(L10n.TrashSettings.dailyDays, defaultValue: defaults.dailyDays),
            entry(L10n.TrashSettings.maxPerFile, defaultValue: defaults.maxPerFile),
            entry(L10n.TrashSettings.checkpointMinutes, defaultValue: defaults.sessionCheckpointMinutes),
            L10n.TrashSettings.versionsEnvironmentNote,
        ])
    }

    static func entry(_ title: String, _ help: String? = nil, defaultValue: Int? = nil) -> String {
        let hint = [help, defaultValue.map { L10n.Common.defaultValue(String($0)) }].compactMap(\.self)
        return [title, hint.joined(separator: " ")].joined(separator: "\n")
    }

    private static func paragraphs(_ parts: [String]) -> String {
        parts.joined(separator: "\n\n")
    }
}
