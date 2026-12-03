import CoreModels
import DesignSystem
import Localization
import SwiftUI

extension TransferOperation {
    var progressTitle: String {
        switch self {
        case .copy: L10n.Browse.progressCopying
        case .move: L10n.Browse.progressMoving
        }
    }

    var progressIcon: Image {
        switch self {
        case .copy: IconKit.copy
        case .move: IconKit.move
        }
    }
}
