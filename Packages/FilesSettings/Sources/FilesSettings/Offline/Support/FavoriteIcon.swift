import DesignSystem
import NXTFoundation
import SwiftUI

/// Bridges the backend's favorite `icon` string (a Heroicon component name, optionally
/// `"<variant>:Name"`, default `"outline:StarIcon"`; `FAVORITES_DEFAULT_ICON`) to an SF
/// Symbol for display, and back: the picker writes the same bare names the web client uses
/// (`frontend/src/components/FavoriteEditDialog.vue`'s `ICON_NAMES`), so a favorite shows
/// the matching glyph on both platforms.
public enum FavoriteIcon {
    /// The pickable names, in the web client's order.
    public static let names: [String] = [
        "StarIcon", "FolderIcon", "HomeIcon", "HeartIcon", "DocumentTextIcon", "PhotoIcon",
        "VideoCameraIcon", "MusicalNoteIcon", "CloudIcon", "ArchiveBoxIcon", "BookmarkIcon",
        "GlobeAltIcon", "UserIcon", "UsersIcon", "BuildingOfficeIcon", "BriefcaseIcon",
        "Cog6ToothIcon", "WrenchIcon", "CreditCardIcon", "InboxIcon", "CalendarIcon",
        "EnvelopeIcon", "MapPinIcon", "AcademicCapIcon", "TagIcon", "ShieldCheckIcon",
        "ChartBarIcon", "ClipboardDocumentIcon", "RectangleStackIcon", "CodeBracketIcon",
        "CpuChipIcon", "ServerIcon", "ComputerDesktopIcon", "FolderOpenIcon", "GiftIcon",
        "TruckIcon",
    ]

    public static let fallbackName = "StarIcon"
    private static let folderName = "FolderIcon"

    private static let solidOnlyNames: Set<String> = [
        "PhotoIcon", "CalendarIcon", "ClipboardDocumentIcon", "ComputerDesktopIcon",
    ]

    public static func names(isSolid: Bool, keeping chosen: String) -> [String] {
        names.filter { isSolid || $0 == chosen || !solidOnlyNames.contains($0) }
    }

    public static func symbol(for token: String?) -> Image {
        Image(systemName: symbolName(for: token))
    }

    public static func rowSymbol(for token: String?) -> Image {
        isFolderDefault(token) ? IconKit.folderFill : symbol(for: token)
    }

    static func isFolderDefault(_ token: String?) -> Bool {
        guard let name = bareName(token) else { return true }
        return name == folderName && !isFilled(token)
    }

    static func symbolName(for token: String?) -> String {
        guard let bare = bareName(token), let symbol = symbolByName[bare] else {
            return symbolByName[fallbackName] ?? "star"
        }
        return symbol
    }

    /// Drops an `"outline:"` / `"solid:"` prefix, returning the bare Heroicon name.
    public static func bareName(_ token: String?) -> String? {
        guard let token = token?.trimmed, !token.isEmpty else { return nil }
        if let colon = token.firstIndex(of: ":") {
            return String(token[token.index(after: colon)...])
        }
        return token
    }

    public static func isFilled(_ token: String?) -> Bool {
        guard let token = token?.trimmed,
              let colon = token.firstIndex(of: ":") else { return false }
        return token[..<colon].lowercased() == "solid"
    }

    public static func token(name: String, filled: Bool) -> String {
        "\(filled ? "solid" : "outline"):\(name)"
    }

    private static let symbolByName: [String: String] = [
        "StarIcon": "star",
        "FolderIcon": "folder",
        "HomeIcon": "house",
        "HeartIcon": "heart",
        "DocumentTextIcon": "doc.text",
        "PhotoIcon": "photo",
        "VideoCameraIcon": "video",
        "MusicalNoteIcon": "music.note",
        "CloudIcon": "cloud",
        "ArchiveBoxIcon": "archivebox",
        "BookmarkIcon": "bookmark",
        "GlobeAltIcon": "globe",
        "UserIcon": "person",
        "UsersIcon": "person.2",
        "BuildingOfficeIcon": "building.2",
        "BriefcaseIcon": "briefcase",
        "Cog6ToothIcon": "gearshape",
        "WrenchIcon": "wrench",
        "CreditCardIcon": "creditcard",
        "InboxIcon": "tray",
        "CalendarIcon": "calendar",
        "EnvelopeIcon": "envelope",
        "MapPinIcon": "mappin",
        "AcademicCapIcon": "graduationcap",
        "TagIcon": "tag",
        "ShieldCheckIcon": "checkmark.shield",
        "ChartBarIcon": "chart.bar",
        "ClipboardDocumentIcon": "doc.on.clipboard",
        "RectangleStackIcon": "rectangle.stack",
        "CodeBracketIcon": "chevron.left.forwardslash.chevron.right",
        "CpuChipIcon": "cpu",
        "ServerIcon": "server.rack",
        "ComputerDesktopIcon": "desktopcomputer",
        "FolderOpenIcon": "folder.badge.gearshape",
        "GiftIcon": "gift",
        "TruckIcon": "box.truck",
    ]
}
