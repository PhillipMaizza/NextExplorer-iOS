#if os(iOS)
    import ComposableArchitecture
    import DesignSystem
    import Localization
    import SwiftUI

    struct PadFavoritesChrome: ViewModifier {
        let store: StoreOf<FavoritesFeature>
        @Binding var isGrid: Bool

        func body(content: Content) -> some View {
            content.modifier(PadSelectChrome(
                isSelecting: store.isSelecting,
                isAllSelected: store.isAllSelected,
                canSelect: !store.favorites.isEmpty && !store.isSearching,
                isBarShown: store.isSelecting && !store.selectedFavoriteIDs.isEmpty && store.canActOnSelection,
                onToggle: { store.send(.selectModeToggled, animation: DSMotion.selectModeStep) },
                onSelectAll: { store.send(store.isAllSelected ? .deselectAllTapped : .selectAllTapped) },
                grid: PadGridControls(
                    isGrid: $isGrid,
                    onToggle: { store.send(.preferenceToggled($0, $1)) }
                )
            ) {
                if let action = store.selectedOfflineAction {
                    PadSelectionBarItem(action.title, action.icon, role: action == .remove ? .destructive : nil) {
                        store.send(.bulkOfflineTapped)
                    }
                }
                if store.dataSource == .live {
                    PadSelectionBarItem(L10n.Favorites.actionRemoveFromFavorites, IconKit.unfavorite) {
                        store.send(.bulkRemoveTapped)
                    }
                }
            })
        }
    }
#endif
