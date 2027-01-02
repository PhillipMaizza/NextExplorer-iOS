import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization

@MainActor
extension BrowseQuickAction {
    /// What `item` offers on this screen; nothing while selecting, where a tap picks instead.
    static func actions(for item: FileItem, store: StoreOf<BrowseFeature>) -> [BrowseQuickAction] {
        let state = store.state
        guard !state.isSelecting else { return [] }
        var actions: [BrowseQuickAction] = []
        // Device content cannot be deleted, only taken off the device, as on the tab's own rows.
        if state.shouldShowDeviceContent, state.offlineItemIDs.contains(item.id) {
            actions.append(BrowseQuickAction(
                title: L10n.Browse.actionRemoveFromOffline,
                icon: IconKit.availableOffline,
                tint: .negative,
                perform: { store.send(.offlineToggleButtonTapped(item)) }
            ))
        }
        if state.access?.canDelete ?? false {
            actions.append(BrowseQuickAction(
                title: L10n.Common.delete,
                icon: IconKit.delete,
                tint: .negative,
                perform: { store.send(.deleteButtonTapped(item)) }
            ))
        }
        // Only folders can be favorited: the server 400s on anything else.
        if item.isDirectory, !state.shouldShowDeviceContent {
            let favorite = FavoriteToggle(isFavorite: state.favoritePaths.contains(item.id))
            actions.append(BrowseQuickAction(
                title: favorite.title,
                icon: favorite.icon,
                tint: .primaryDS,
                isEnabled: state.hasLoadedFavorites,
                perform: { store.send(.favoriteToggleButtonTapped(item)) }
            ))
        }
        if state.access?.canWrite ?? false {
            actions.append(BrowseQuickAction(
                title: L10n.Browse.actionRename,
                icon: IconKit.rename,
                tint: .positive,
                perform: { store.send(.renameButtonTapped(item)) }
            ))
        }
        return actions
    }
}
