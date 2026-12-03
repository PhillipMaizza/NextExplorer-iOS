import SwiftUI

public enum DisclosureState: Hashable {
    case collapsed
    case expanded

    public var isExpanded: Bool {
        self == .expanded
    }

    public init(isExpanded: Bool) {
        self = isExpanded ? .expanded : .collapsed
    }

    public var toggled: Self {
        isExpanded ? .collapsed : .expanded
    }

    public mutating func toggle() {
        self = toggled
    }

    public var disclosureChevron: Image {
        isExpanded ? IconKit.chevronDown : IconKit.chevronRight
    }

    public var accessibilityTraits: AccessibilityTraits {
        isExpanded ? .isSelected : []
    }
}
