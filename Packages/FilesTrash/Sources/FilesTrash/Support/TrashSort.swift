import CoreModels
import DesignSystem
import FilesSupport
import Foundation
import Localization
import SwiftUI

/// What the trash list orders by: the Browse fields a deleted item has, with the time it was
/// deleted in place of the time it was modified.
public enum TrashSortOption: String, Hashable, Sendable, CaseIterable {
    case name, size, deletedOn, location, deletedBy, removed

    static let menuOptions: [Self] = [.name, .size, .deletedOn]

    public var title: String {
        switch self {
        case .name: L10n.Sort.name
        case .size: L10n.Sort.size
        case .deletedOn: L10n.Trash.columnDeletedOn
        case .location: L10n.Trash.columnOriginalLocation
        case .deletedBy: L10n.Trash.columnDeletedBy
        case .removed: L10n.Trash.columnRemoved
        }
    }

    public var icon: Image {
        switch self {
        case .name, .location, .deletedBy: IconKit.textformat
        case .size: IconKit.drive
        case .deletedOn, .removed: IconKit.calendar
        }
    }
}

extension TrashItem {
    /// The size and deletion time as the sort reads them, an unknown one first in ascending order.
    var sortSize: Int64 {
        size ?? 0
    }

    var sortDeletedAt: Date {
        deletedAt ?? .distantPast
    }

    var sortExpiresAt: Date {
        expiresAt ?? .distantFuture
    }

    var sortLocation: String {
        isAvailable ? TrashRowText.location(self) : L10n.Trash.unavailable
    }

    var sortDeletedBy: String {
        TrashRowText.deletedBy(self)
    }
}

extension [TrashItem] {
    /// Ordered by `option` in `direction`; items that tie keep a stable order by name.
    func sorted(by option: TrashSortOption, _ direction: SortDirection) -> [TrashItem] {
        switch option {
        case .name: sorted(direction, key: { _ in 0 }, compare: Self.compare)
        case .size: sorted(direction, key: \.sortSize, compare: Self.compare)
        case .deletedOn: sorted(direction, key: \.sortDeletedAt, compare: Self.compare)
        case .removed: sorted(direction, key: \.sortExpiresAt, compare: Self.compare)
        case .location: sorted(direction, key: \.sortLocation) { $0.localizedStandardCompare($1) }
        case .deletedBy: sorted(direction, key: \.sortDeletedBy) { $0.localizedStandardCompare($1) }
        }
    }

    private func sorted<Key>(
        _ direction: SortDirection,
        key: (TrashItem) -> Key,
        compare: (Key, Key) -> ComparisonResult
    ) -> [TrashItem] {
        let keys = map(key)
        let wanted = direction == .ascending ? ComparisonResult.orderedAscending : .orderedDescending
        return indices
            .sorted { lhs, rhs in
                let order = compare(keys[lhs], keys[rhs])
                guard order == .orderedSame else { return order == wanted }
                return self[lhs].name.localizedStandardCompare(self[rhs].name) == wanted
            }
            .map { self[$0] }
    }

    private static func compare<Value: Comparable>(_ lhs: Value, _ rhs: Value) -> ComparisonResult {
        lhs < rhs ? .orderedAscending : lhs > rhs ? .orderedDescending : .orderedSame
    }
}

extension TrashSortOption: SortChoice {}
