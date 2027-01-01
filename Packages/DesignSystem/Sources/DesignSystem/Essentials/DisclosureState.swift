import Localization
import SwiftUI

public enum DisclosureState: Hashable {
    case collapsed
    case expanded

    public var accessibilityValue: String {
        switch self {
        case .collapsed: L10n.Common.collapsed
        case .expanded: L10n.Common.expanded
        }
    }

    public var isExpanded: Bool {
        self == .expanded
    }

    public init(isExpanded: Bool) {
        self = isExpanded ? .expanded : .collapsed
    }

    var toggled: Self {
        isExpanded ? .collapsed : .expanded
    }

    public mutating func toggle() {
        self = toggled
    }

    var accessibilityTraits: AccessibilityTraits {
        isExpanded ? .isSelected : []
    }
}
