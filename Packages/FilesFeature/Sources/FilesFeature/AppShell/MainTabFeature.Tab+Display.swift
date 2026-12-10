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
        case .browse: IconKit.regularSidebarBrowse
        case .favorites: IconKit.regularSidebarFavorites
        case .shared: IconKit.regularSidebarShared
        case .downloads: IconKit.regularSidebarOffline
        case .settings: IconKit.regularSidebarSettings
        case .trash: IconKit.regularSidebarTrash
        }
    }

    func icon(isSelected: Bool) -> Image {
        switch self {
        case .browse: isSelected ? IconKit.tabBrowseFill : IconKit.tabBrowse
        case .favorites: isSelected ? IconKit.tabFavoritesFill : IconKit.tabFavorites
        case .shared: isSelected ? IconKit.tabShareFill : IconKit.tabShare
        case .downloads: isSelected ? IconKit.tabDownloadsFill : IconKit.tabDownloads
        case .settings: isSelected ? IconKit.tabSettingsFill : IconKit.tabSettings
        case .trash: IconKit.delete
        }
    }

    func smallIcon(isSelected: Bool) -> Image {
        switch self {
        case .browse: isSelected ? IconKit.tabBrowseFillSmall : IconKit.tabBrowseSmall
        case .favorites: isSelected ? IconKit.tabFavoritesFillSmall : IconKit.tabFavoritesSmall
        case .shared: isSelected ? IconKit.tabShareFillSmall : IconKit.tabShareSmall
        case .downloads: isSelected ? IconKit.tabDownloadsFillSmall : IconKit.tabDownloadsSmall
        case .settings: isSelected ? IconKit.tabSettingsFillSmall : IconKit.tabSettingsSmall
        case .trash: IconKit.delete
        }
    }
}
