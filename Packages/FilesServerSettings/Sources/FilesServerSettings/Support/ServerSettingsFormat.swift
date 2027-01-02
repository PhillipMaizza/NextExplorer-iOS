import CoreModels
import FilesSupport
import Foundation
import Localization

enum ServerSettingsFormat {
    static func bytes(_ count: Int) -> String {
        DownloadProgressText.bytes(Int64(count), locale: LocalizationOverride.locale)
    }

    static func dateAndTime(_ date: Date) -> String {
        date.formatted(date: .abbreviated, time: .shortened)
    }

    static func dateAndTime(iso: String?) -> String? {
        iso.flatMap(ServerTimestamp.date(from:)).map(dateAndTime)
    }
}

extension TrashZone {
    var stateLine: String {
        guard !isAvailable else { return L10n.TrashSettings.available }
        switch reason {
        case .replaced: return L10n.TrashSettings.unavailableReplaced
        case .unreadable: return L10n.TrashSettings.unavailableUnreadable
        case .missing, nil: return L10n.TrashSettings.unavailableMissing
        }
    }

    var budgetLine: String {
        budgetBytes.map(ServerSettingsFormat.bytes) ?? L10n.TrashSettings.noBudget
    }

    var lastCleanUp: String {
        ServerSettingsFormat.dateAndTime(iso: lastPass?.at) ?? L10n.TrashSettings.never
    }

    public var lastPassLine: String {
        guard let pass = lastPass else { return L10n.TrashSettings.never }
        let when = ServerSettingsFormat.dateAndTime(iso: pass.at) ?? L10n.TrashSettings.never
        return L10n.TrashSettings.lastPassPurged(when, pass.purged)
    }
}

extension FileVersion {
    var sizeLine: String {
        ServerSettingsFormat.bytes(Int(size))
    }
}
