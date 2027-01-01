import CoreModels
import DesignSystem
import FilesSupport
import Foundation
import Localization
import NXTFoundation

/// The words a trash row shows beside the name, shared by the list, the Mac table and VoiceOver.
enum TrashRowText {
    private static let noBreakSpace = "\u{00A0}"

    /// Where it was deleted from: the personal folder or a volume, and the folder inside it.
    static func location(_ item: TrashItem) -> String {
        guard let location = item.location else { return L10n.Trash.locationUnknown }
        let root = if location.isPersonal {
            isOwnPersonalFolder(item) ? L10n.Browse.myFiles : L10n.Trash.locationPersonal
        } else {
            location.name ?? L10n.Trash.locationUnknown
        }
        return location.parent.isEmpty ? root : PathTrail.text("\(root)/\(location.parent)")
    }

    private static func isOwnPersonalFolder(_ item: TrashItem) -> Bool {
        guard let openPath = item.openPath else { return false }
        return openPath == PersonalSpace.rootPath || openPath.hasPrefix(PersonalSpace.rootPath + "/")
    }

    static func deletedBy(_ item: TrashItem) -> String {
        if item.deletedBy.isYou {
            return L10n.Trash.deletedByYou
        }
        switch item.deletedBy.label {
        case TrashItem.DeletedBy.shareLinkLabel: return L10n.Trash.deletedByShareLink
        case let .some(label) where !label.isEmpty: return label
        default: return L10n.Trash.deletedByUnknown
        }
    }

    static func deletedOn(_ item: TrashItem) -> String? {
        item.deletedAt?.formatted(date: .abbreviated, time: .omitted)
    }

    static func removal(_ item: TrashItem, now: Date, calendar: Calendar) -> String? {
        guard let days = item.daysUntilRemoval(now: now, calendar: calendar) else { return nil }
        return days == 0 ? L10n.Trash.deletedForGoodToday : L10n.Trash.deletedForGoodIn(days)
    }

    static func daysLeft(_ item: TrashItem, now: Date, calendar: Calendar) -> String? {
        item.daysUntilRemoval(now: now, calendar: calendar).map { $0 == 0 ? L10n.Browse.today : $0.formatted() }
    }

    /// How long until it goes, as a plain count ("30 days") in the app's language.
    static func timeLeft(_ item: TrashItem, now: Date, calendar: Calendar) -> String? {
        guard let days = item.daysUntilRemoval(now: now, calendar: calendar) else { return nil }
        guard days > 0 else { return L10n.Trash.removedToday }
        return DayCount.text(days)
    }

    @MainActor
    static func subtitle(
        _ item: TrashItem,
        sortedBy sort: TrashSortOption = .name,
        now: Date,
        calendar: Calendar
    ) -> String {
        var parts = [sortedValue(item, sort), location(item)].compactMap(\.self)
        if !item.isAvailable {
            parts.append(L10n.Trash.unavailable)
        } else if let days = item.daysUntilRemoval(now: now, calendar: calendar), days > 0,
                  let left = timeLeft(item, now: now, calendar: calendar)
        {
            let line = L10n.Trash.timeLeft(left).replacingOccurrences(of: " ", with: noBreakSpace)
            return parts.joined(separator: InspectorMetrics.separator) + "\n" + line
        }
        return parts.joined(separator: InspectorMetrics.separator)
    }

    @MainActor
    private static func sortedValue(_ item: TrashItem, _ sort: TrashSortOption) -> String? {
        switch sort {
        case .size: item.size.map { FileSizeFormat.string($0) }
        case .deletedOn: deletedOn(item).map { L10n.Trash.deletedOnDate($0) }
        case .name, .location, .deletedBy, .removed: nil
        }
    }

    static func inTrash(_ item: TrashItem, now: Date, calendar: Calendar) -> String {
        timeLeft(item, now: now, calendar: calendar).map { L10n.Trash.inTrashFor($0) } ?? L10n.Trash.inTrash
    }

    static func warning(_ item: TrashItem, now: Date, calendar: Calendar) -> String? {
        item.isAvailable && item.daysUntilRemoval(now: now, calendar: calendar) == 0 ? L10n.Trash.lastDay : nil
    }

    static func history(_ item: TrashItem) -> String? {
        let deleter: String? = switch mark(item) {
        case let .person(name): L10n.Trash.deletedBy(name)
        case .shareLink: L10n.Trash.deletedThroughShareLink
        case nil: nil
        }
        let parts = [deleter, item.shareCount > 0 ? L10n.Trash.sharesBadge : nil].compactMap(\.self)
        return parts.isEmpty ? nil : parts.joined(separator: InspectorMetrics.separator)
    }

    static func mark(_ item: TrashItem) -> FileRowMark? {
        guard !item.deletedBy.isYou else { return nil }
        switch item.deletedBy.label {
        case TrashItem.DeletedBy.shareLinkLabel: return .shareLink
        case let .some(name) where !name.isEmpty: return .person(name)
        default: return nil
        }
    }

    /// The extension a row's file icon is chosen by.
    static func kind(_ name: String, isDirectory: Bool) -> String {
        isDirectory ? FileItem.directoryKind : (name as NSString).pathExtension.lowercased()
    }

    @MainActor
    static func sizeText(isDirectory: Bool, size: Int64?) -> String {
        isDirectory ? L10n.Browse.noValue : size.map(FileSizeFormat.string) ?? ""
    }
}

extension FileItem {
    init(trashed name: String, isDirectory: Bool) {
        self.init(
            name: name,
            path: "",
            dateModified: Self.unknownDate,
            size: 0,
            kind: TrashRowText.kind(name, isDirectory: isDirectory)
        )
    }
}
