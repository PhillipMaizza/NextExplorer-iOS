import DesignSystem
import Localization
import SwiftUI

extension FailureDetails {
    var toggleTitle: String {
        switch self {
        case .hidden: L10n.EmptyGuide.showDetails
        case .shown: L10n.EmptyGuide.hideDetails
        }
    }

    var toggleIcon: Image {
        switch self {
        case .hidden: IconKit.chevronDown
        case .shown: IconKit.chevronUp
        }
    }
}
