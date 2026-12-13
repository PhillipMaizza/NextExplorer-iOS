import DesignSystem
import Localization
import SwiftUI

public enum FavoriteToggle: CaseIterable {
    case add
    case remove

    public init(isFavorite: Bool) {
        self = isFavorite ? .remove : .add
    }

    public var title: String {
        switch self {
        case .add: L10n.Browse.actionAddToFavorites
        case .remove: L10n.Browse.actionRemoveFromFavorites
        }
    }

    public var icon: Image {
        switch self {
        case .add: IconKit.star
        case .remove: IconKit.starFill
        }
    }

    public var menuIcon: Image {
        switch self {
        case .add: IconKit.star
        case .remove: IconKit.unfavorite
        }
    }
}
