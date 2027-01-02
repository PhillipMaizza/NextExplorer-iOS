import DesignSystem
import Localization
import SwiftUI

extension SystemSharePhase {
    var glyphTint: Color {
        switch self {
        case .failed: Color.negativeText
        case .idle, .preparing: Color.primaryDS
        }
    }

    var accessibilityValue: String {
        switch self {
        case .failed: L10n.OpenWith.failed
        case .idle, .preparing: ""
        }
    }
}
