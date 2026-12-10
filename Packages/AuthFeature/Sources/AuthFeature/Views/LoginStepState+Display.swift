import DesignSystem
import SwiftUI

extension LoginStepState {
    var badgeFill: Color {
        self == .upcoming ? .regularChromeButton : .accent
    }

    var titleTrait: Typography.Trait {
        self == .current ? .semibold : .regular
    }

    var titleColor: Color {
        self == .upcoming ? .regularChromeSecondary : .regularChromeText
    }

    var numberColor: Color {
        self == .current ? .onAccent : .regularChromeSecondary
    }

    var isSelected: Bool {
        self == .current
    }

    var accessibilityTraits: AccessibilityTraits {
        isSelected ? .isSelected : []
    }
}
