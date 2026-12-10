import DesignSystem
import Localization
import SwiftUI

extension SystemSharePhase {
    var tint: Color {
        self == .failed ? Color.negative : Color.primaryDS
    }

    var glyphTint: Color {
        self == .failed ? Color.negativeText : Color.primaryDS
    }

    var accessibilityValue: String {
        self == .failed ? L10n.OpenWith.failed : ""
    }
}
