import DesignSystem
import SwiftUI

extension LoginStepState {
    var badgeFill: Color {
        self == .upcoming ? .macChromeButton : .accent
    }

    var titleTrait: Typography.Trait {
        self == .current ? .semibold : .regular
    }

    var titleColor: Color {
        self == .upcoming ? .macChromeSecondary : .macChromeText
    }

    var numberColor: Color {
        self == .current ? .onAccent : .macChromeSecondary
    }

    var isSelected: Bool {
        self == .current
    }

    var accessibilityTraits: AccessibilityTraits {
        isSelected ? .isSelected : []
    }
}
