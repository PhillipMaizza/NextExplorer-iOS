import DesignSystem
import Localization
import SwiftUI

enum FavoriteToggle: CaseIterable {
    case add
    case remove

    init(isFavorite: Bool) {
        self = isFavorite ? .remove : .add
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

    var menuIcon: Image {
        switch self {
        case .add: IconKit.star
        case .remove: IconKit.unfavorite
        }
    }
}
