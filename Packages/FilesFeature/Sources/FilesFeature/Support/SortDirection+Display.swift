import SwiftUI

extension BrowseFeature.SortDirection {
    init(_ order: SortOrder) {
        self = order == .forward ? .ascending : .descending
    }

    var sortOrder: SortOrder {
        self == .ascending ? .forward : .reverse
    }

    var toggled: Self {
        self == .ascending ? .descending : .ascending
    }
}
