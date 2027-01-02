import DesignSystem
import Localization
import SwiftUI

/// Items the user asked to take out of Available Offline, held until they confirm. Removing deletes
/// the copy on this device, so every surface asks first.
public struct OfflineRemovalRequest: Equatable, Sendable {
    public let paths: [String]
    public let names: [String]
    /// Set when the picked items are everything left in the kept folder on screen: the folder itself
    /// comes off instead (`paths` names it), and the confirmation says so.
    public var emptiedFolderName: String?

    public init(paths: [String], names: [String], emptiedFolderName: String? = nil) {
        self.paths = paths
        self.names = names
        self.emptiedFolderName = emptiedFolderName
    }

    var title: String {
        Self.title(names: names)
    }

    public static func title(names: [String]) -> String {
        names.count == 1 ? L10n.Offline.removeItemTitle(names[0]) : L10n.Offline.removeItemsTitle(names.count)
    }

    public static func message(count: Int) -> String {
        count == 1 ? L10n.Offline.removeItemMessage : L10n.Offline.removeItemsMessage
    }

    var message: String {
        emptiedFolderName.map { L10n.Offline.removeEmptiesFolderMessage($0) } ?? Self.message(count: names.count)
    }
}

public extension OfflineRemovalRequest {
    /// Taking `items` off the device: one the user pinned is unpinned, one kept only through a pinned
    /// folder is left out of it while the folder stays pinned. An item inside another picked one comes
    /// off with it, so it is not named twice. `nil` when none of them can come off.
    static func removing(
        _ items: [(path: String, name: String)],
        pinnedPaths: Set<String>,
        coveringRoot: (String) -> String?
    ) -> OfflineRemovalRequest? {
        let removable = items.filter { pinnedPaths.contains($0.path) || coveringRoot($0.path) != nil }
        let paths = Set(removable.map(\.path))
        var kept: [(path: String, name: String)] = []
        for item in removable where !kept.contains(where: { $0.path == item.path }) {
            guard !paths.contains(where: { item.path.hasPrefix($0 + "/") }) else { continue }
            kept.append(item)
        }
        return kept.isEmpty ? nil : OfflineRemovalRequest(paths: kept.map(\.path), names: kept.map(\.name))
    }
}

/// What the Available Offline button does for a selection: add what is not offline yet, or, when
/// everything already is, remove it (an item kept through a pinned folder comes off on its own).
/// `nil` (button disabled) for no selection.
public enum OfflineBulkAction: Equatable, Sendable {
    case add
    case remove

    public init(isKept: Bool) {
        self = isKept ? .remove : .add
    }

    public static func resolve(selectedIDs: [String], offlineIDs: Set<String>) -> OfflineBulkAction? {
        guard !selectedIDs.isEmpty else { return nil }
        if selectedIDs.contains(where: { !offlineIDs.contains($0) }) {
            return .add
        }
        return .remove
    }

    public var title: String {
        switch self {
        case .remove: L10n.Browse.actionRemoveFromOffline
        case .add: L10n.Browse.actionKeepOffline
        }
    }

    public var icon: Image {
        IconKit.availableOffline
    }
}
