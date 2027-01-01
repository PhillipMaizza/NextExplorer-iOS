import CoreModels
import DesignSystem
import Localization
import SwiftUI

extension MainTabFeature.Tab {
    var title: String {
        switch self {
        case .browse: L10n.Tab.browse
        case .favorites: L10n.Tab.favorites
        case .shared: L10n.Tab.shared
        case .downloads: L10n.Tab.offline
        case .settings: L10n.Tab.settings
        case .trash: L10n.Trash.title
        }
    }

    var accessibilityIdentifier: String {
        switch self {
        case .browse: AccessibilityIdentifiers.Tab.browse
        case .favorites: AccessibilityIdentifiers.Tab.favorites
        case .shared: AccessibilityIdentifiers.Tab.shared
        case .downloads: AccessibilityIdentifiers.Tab.downloads
        case .settings: AccessibilityIdentifiers.Tab.settings
        case .trash: AccessibilityIdentifiers.Tab.trash
        }
    }

    var macSidebarIcon: Image {
        switch self {
        case .browse: IconKit.folder
        case .favorites: IconKit.regularSidebarFavorites
        case .shared: IconKit.link
        case .downloads: IconKit.availableOffline
        case .settings: IconKit.gearshape
        case .trash: IconKit.delete
        }
    }

    func icon(isSelected: Bool) -> Image {
        switch self {
        case .browse: isSelected ? IconKit.tabBrowseFill : IconKit.folder
        case .favorites: isSelected ? IconKit.starFill : IconKit.star
        case .shared: IconKit.link
        case .downloads: IconKit.availableOffline
        case .settings: isSelected ? IconKit.tabSettingsFill : IconKit.gearshape
        case .trash: IconKit.delete
        }
    }
}
