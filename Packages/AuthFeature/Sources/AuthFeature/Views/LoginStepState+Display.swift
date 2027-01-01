import DesignSystem
import SwiftUI

extension LoginStepState {
    var badgeFill: Color {
        switch self {
        case .upcoming: .regularChromeButton
        case .done, .current: .accent
        }
    }

    var titleTrait: Typography.Trait {
        switch self {
        case .current: .semibold
        case .done, .upcoming: .regular
        }
    }

    var titleColor: Color {
        switch self {
        case .upcoming: .secondaryDS
        case .done, .current: .regularChromeText
        }
    }

    var numberColor: Color {
        switch self {
        case .current: .onAccent
        case .done, .upcoming: .secondaryDS
        }
    }

    var isSelected: Bool {
        self == .current
    }

    var accessibilityTraits: AccessibilityTraits {
        isSelected ? .isSelected : []
    }
}
