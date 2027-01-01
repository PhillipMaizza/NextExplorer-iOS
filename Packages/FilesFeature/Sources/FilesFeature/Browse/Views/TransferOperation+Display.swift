import CoreModels
import DesignSystem
import Localization
import SwiftUI

extension TransferOperation {
    func progressTitle(for items: [FileItem]) -> String {
        guard let first = items.first else {
            return switch self {
            case .copy: L10n.Browse.progressCopying
            case .move: L10n.Browse.progressMoving
            }
        }
        let name = items.count == 1 ? first.name : L10n.Shared.itemCount(items.count)
        return switch self {
        case .copy: L10n.Browse.progressCopyingNamed(name)
        case .move: L10n.Browse.progressMovingNamed(name)
        }
    }

    var progressIcon: Image {
        switch self {
        case .copy: IconKit.copy
        case .move: IconKit.move
        }
    }
}
