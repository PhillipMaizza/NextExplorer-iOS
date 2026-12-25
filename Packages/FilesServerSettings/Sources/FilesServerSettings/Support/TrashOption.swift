import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

enum TrashOption: Equatable, Identifiable {
    case trash(TrashSettings)
    case versions(VersionsSettings)

    enum ID {
        case trash, versions
    }

    static func options(trash: TrashSettings?, versions: VersionsSettings?) -> [Self] {
        [trash.map(Self.trash), versions.map(Self.versions)].compactMap(\.self)
    }

    var id: ID {
        switch self {
        case .trash: .trash
        case .versions: .versions
        }
    }

    var title: String {
        switch self {
        case .trash: L10n.TrashSettings.trashHeader
        case .versions: L10n.TrashSettings.versionsHeader
        }
    }

    var icon: Image {
        switch self {
        case .trash: IconKit.delete
        case .versions: IconKit.time
        }
    }

    var isOn: Bool {
        switch self {
        case let .trash(settings): settings.isEnabled
        case let .versions(settings): settings.isEnabled
        }
    }

    var summary: String? {
        guard isOn else { return nil }
        return switch self {
        case let .trash(settings): L10n.ActivityLog.keptFor(DayCount.text(settings.retentionDays))
        case let .versions(settings): L10n.TrashSettings.maxPerFileSummary(settings.maxPerFile)
        }
    }
}
