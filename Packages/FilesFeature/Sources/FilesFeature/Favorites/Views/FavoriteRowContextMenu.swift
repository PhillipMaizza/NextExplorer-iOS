import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSettings
import FilesSupport
import Localization
import SwiftUI

/// The `…` / long press action menu for one favorite, shared by the Favorites list rows and
/// grid cells. Edit (rename/recolor), then remove from favorites.
struct FavoriteRowContextMenu: View {
    /// Showing the saved list with no network: only taking a kept folder off the device works.
    let isOffline: Bool
    let isKept: Bool
    let isLaunchFolder: Bool
    let onInfo: () -> Void
    let onEdit: () -> Void
    let onOfflineToggle: () -> Void
    let onLaunchFolderToggle: () -> Void
    let onRemove: () -> Void
    @Environment(\.isRegularLayout) private var isRegularLayout

    var body: some View {
        if !isOffline {
            Section {
                if isRegularLayout {
                    Button(action: onInfo) {
                        Label { Text(L10n.Browse.actionGetInfo) } icon: { MenuIcon.getInfo.image }
                    }
                    .tint(.primaryDS)
                    .regularMenuShortcut("i")
                }
                Button(action: onEdit) {
                    Label { Text(L10n.Favorites.actionEdit) } icon: { MenuIcon.rename.image }
                }
                .tint(.primaryDS)
            }
        }
        Section {
            // A folder kept through a pinned parent removes that parent, after a confirmation naming it.
            if !isOffline || isKept {
                RemovableMenuButton(
                    title: OfflineBulkAction(isKept: isKept).title,
                    icon: MenuIcon.keepOffline.image,
                    isRemoval: isKept
                ) {
                    onOfflineToggle()
                }
            }
            if !isOffline {
                LaunchFolderMenuButton(
                    toggle: LaunchFolderToggle(isLaunchFolder: isLaunchFolder),
                    onToggle: onLaunchFolderToggle
                )
                RemovableMenuButton(
                    title: L10n.Favorites.actionRemoveFromFavorites,
                    icon: MenuIcon.unfavorite.image,
                    isRemoval: true
                ) {
                    onRemove()
                }
            }
        }
    }
}

extension StoreOf<FavoritesFeature> {
    /// The action menu of one favorite, for every list, grid and table that shows it.
    func contextMenu(for favorite: Favorite) -> FavoriteRowContextMenu {
        FavoriteRowContextMenu(
            isOffline: state.dataSource != .live,
            isKept: state.offlineFavoriteIDs.contains(favorite.id),
            isLaunchFolder: state.launchFolder == favorite.folderItem.id,
            onInfo: { self.send(.infoButtonTapped(favorite)) },
            onEdit: { self.send(.editButtonTapped(favorite)) },
            onOfflineToggle: { self.send(.offlineToggleButtonTapped(favorite)) },
            onLaunchFolderToggle: { self.send(.launchFolderToggleButtonTapped(path: favorite.folderItem.id)) },
            onRemove: { self.send(.removeButtonTapped(favorite)) }
        )
    }
}

#Preview("Online") {
    Menu(SampleName.projects) {
        FavoriteRowContextMenu(
            isOffline: false,
            isKept: true,
            isLaunchFolder: false,
            onInfo: {},
            onEdit: {},
            onOfflineToggle: {},
            onLaunchFolderToggle: {},
            onRemove: {}
        )
    }
    .padding()
}

#Preview("Saved copy") {
    Menu(SampleName.projects) {
        FavoriteRowContextMenu(
            isOffline: true,
            isKept: true,
            isLaunchFolder: false,
            onInfo: {},
            onEdit: {},
            onOfflineToggle: {},
            onLaunchFolderToggle: {},
            onRemove: {}
        )
    }
    .padding()
}
