import DesignSystem
import Localization
import SwiftUI

public enum SortOption: String, Hashable, Sendable, CaseIterable {
    case name, size, dateModified, kind

    public var title: String {
        switch self {
        case .name: L10n.Sort.name
        case .size: L10n.Sort.size
        case .dateModified: L10n.Sort.dateModified
        case .kind: L10n.Sort.kind
        }
    }

    public var icon: Image {
        switch self {
        case .name: IconKit.textformat
        case .size: IconKit.drive
        case .dateModified: IconKit.calendar
        case .kind: IconKit.tag
        }
    }
}

public enum SortDirection: String, Hashable, Sendable, CaseIterable {
    case ascending, descending

    public var title: String {
        switch self {
        case .ascending: L10n.Sort.ascending
        case .descending: L10n.Sort.descending
        }
    }

    public var icon: Image {
        switch self {
        case .ascending: IconKit.sortAscending
        case .descending: IconKit.sortDescending
        }
    }
}
