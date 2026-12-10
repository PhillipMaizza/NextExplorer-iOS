import SwiftUI

public enum SortIndicator: Hashable, Sendable, CaseIterable {
    case none
    case ascending
    case descending

    public init(isAscending: Bool) {
        self = isAscending ? .ascending : .descending
    }

    public var isSorted: Bool {
        self != .none
    }

    public var icon: Image? {
        switch self {
        case .none: nil
        case .ascending: IconKit.chevronUp
        case .descending: IconKit.chevronDown
        }
    }

    public var foreground: Color {
        isSorted ? .regularChromeText : .regularChromeSecondary
    }
}
