import Localization
import SwiftUI

public enum SortIndicator: Hashable, Sendable, CaseIterable {
    case none
    case ascending
    case descending

    public init(isAscending: Bool) {
        self = isAscending ? .ascending : .descending
    }

    public var accessibilityValue: String {
        switch self {
        case .none: ""
        case .ascending: L10n.Sort.ascending
        case .descending: L10n.Sort.descending
        }
    }

    var isSorted: Bool {
        self != .none
    }

    public var icon: Image? {
        switch self {
        case .none: nil
        case .ascending: IconKit.chevronUp
        case .descending: IconKit.chevronDown
        }
    }

    var foreground: Color {
        isSorted ? .regularChromeText : .secondaryDS
    }
}
