import SwiftUI

public extension SortDirection {
    init(_ order: SortOrder) {
        self = order == .forward ? .ascending : .descending
    }

    var sortOrder: SortOrder {
        switch self {
        case .ascending: .forward
        case .descending: .reverse
        }
    }

    var toggled: Self {
        switch self {
        case .ascending: .descending
        case .descending: .ascending
        }
    }

    func ordered<Element>(_ ascending: [Element]) -> [Element] {
        switch self {
        case .ascending: ascending
        case .descending: ascending.reversed()
        }
    }

    func afterTapping<Option: Equatable>(_ option: Option, current: Option) -> Self {
        option == current ? toggled : .ascending
    }
}
