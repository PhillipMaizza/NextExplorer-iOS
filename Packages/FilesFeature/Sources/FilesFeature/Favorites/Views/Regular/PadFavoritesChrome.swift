#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSettings
    import FilesSupport
    import Localization
    import SwiftUI

    struct PadFavoritesChrome: ViewModifier {
        let isSelecting: Bool
        let isAllSelected: Bool
        let canSelect: Bool
        let isBarShown: Bool
        let offlineAction: OfflineBulkAction?
        let canRemove: Bool
        let onToggleSelectMode: () -> Void
        let onSelectAll: () -> Void
        let onDeselectAll: () -> Void
        let onPreferenceToggle: (UserPreferenceKey, Bool) -> Void
        let onBulkOffline: () -> Void
        let onBulkRemove: () -> Void
        let isGrid: Bool

        func body(content: Content) -> some View {
            content.modifier(PadSelectChrome(
                isSelecting: isSelecting,
                isAllSelected: isAllSelected,
                canSelect: canSelect,
                isBarShown: isBarShown,
                onToggle: onToggleSelectMode,
                onSelectAll: { isAllSelected ? onDeselectAll() : onSelectAll() },
                grid: PadGridControls(
                    isGrid: isGrid,
                    onToggle: onPreferenceToggle
                )
            ) {
                if let offlineAction {
                    PadSelectionBarItem(offlineAction.title, offlineAction.icon) {
                        onBulkOffline()
                    }
                }
                if canRemove {
                    PadSelectionBarItem(
                        L10n.Favorites.actionRemoveFromFavorites,
                        IconKit.unfavorite,
                        role: .destructive
                    ) {
                        onBulkRemove()
                    }
                }
            })
        }
    }

    extension StoreOf<FavoritesFeature> {
        func padChrome(isGrid: Bool) -> PadFavoritesChrome {
            PadFavoritesChrome(
                isSelecting: state.isSelecting,
                isAllSelected: state.isAllSelected,
                canSelect: !state.favorites.isEmpty && !state.isSearching,
                isBarShown: state.isSelecting && !state.selectedFavoriteIDs.isEmpty && state.canActOnSelection,
                offlineAction: state.selectedOfflineAction,
                canRemove: state.dataSource == .live,
                onToggleSelectMode: { self.send(.selectModeToggled, animation: DSMotion.selectModeStep) },
                onSelectAll: { self.send(.selectAllButtonTapped) },
                onDeselectAll: { self.send(.deselectAllButtonTapped) },
                onPreferenceToggle: { self.send(.preferenceToggled($0, $1)) },
                onBulkOffline: { self.send(.bulkOfflineButtonTapped) },
                onBulkRemove: { self.send(.bulkRemoveButtonTapped) },
                isGrid: isGrid
            )
        }
    }
#endif
