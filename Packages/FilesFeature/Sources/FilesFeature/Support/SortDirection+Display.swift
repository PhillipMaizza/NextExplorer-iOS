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

    func afterTapping<Option: Equatable>(_ option: Option, current: Option) -> Self {
        option == current ? toggled : .ascending
    }
}
