#if os(iOS)
    import ComposableArchitecture
    import DesignSystem
    import Localization
    import SwiftUI

    struct PadFavoritesChrome: ViewModifier {
        let store: StoreOf<FavoritesFeature>
        @Environment(\.isRegularLayout) private var isRegularLayout

        private var isSelectionBarShown: Bool {
            store.isSelecting && !store.selectedFavoriteIDs.isEmpty && store.canActOnSelection
        }

        func body(content: Content) -> some View {
            content
                .toolbarBackground(isRegularLayout ? .hidden : .automatic, for: .navigationBar)
                .toolbar {
                    if isRegularLayout {
                        PadSelectToolbar(
                            isSelecting: store.isSelecting,
                            isAllSelected: store.isAllSelected,
                            canSelect: !store.favorites.isEmpty && !store.isSearching,
                            onToggle: { store.send(.selectModeToggled, animation: DSMotion.selectModeStep) },
                            onSelectAll: { store.send(store.isAllSelected ? .deselectAllTapped : .selectAllTapped) }
                        )
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: .zero) {
                    if isRegularLayout, isSelectionBarShown {
                        selectionBar
                    }
                }
                .animation(DSMotion.selectModeStep, value: isSelectionBarShown)
        }

        private var selectionBar: some View {
            PadSelectionBar {
                let action = store.selectedOfflineAction
                if let action {
                    PadSelectionBarItem(action.title, action.icon, role: action == .remove ? .destructive : nil) {
                        store.send(.bulkOfflineTapped)
                    }
                }
                if store.dataSource == .live {
                    PadSelectionBarItem(L10n.Favorites.actionRemoveFromFavorites, IconKit.unfavorite) {
                        store.send(.bulkRemoveTapped)
                    }
                }
            }
        }
    }
#endif
