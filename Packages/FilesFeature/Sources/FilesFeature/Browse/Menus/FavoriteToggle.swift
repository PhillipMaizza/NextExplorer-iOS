import DesignSystem
import Localization
import SwiftUI

enum FavoriteToggle: CaseIterable {
    case add
    case remove

    init(isFavorite: Bool) {
        self = isFavorite ? .remove : .add
    }

    var isRemoval: Bool {
        self == .remove
    }

    var title: String {
        switch self {
        case .add: L10n.Browse.actionAddToFavorites
        case .remove: L10n.Browse.actionRemoveFromFavorites
        }
    }

    var icon: Image {
        switch self {
        case .add: IconKit.star
        case .remove: IconKit.starFill
        }
    }
}
