#if os(iOS)
    import ComposableArchitecture
    import DesignSystem
    import Localization
    import SwiftUI

    struct OfflineCompactToolbar: ToolbarContent {
        let store: StoreOf<OfflineTabFeature>
        let isSelectAvailable: Bool
        let pinnedPaths: [String]
        let isGridView: Bool
        let onToggleViewMode: () -> Void
        let onSort: () -> Void

        private var isAllSelected: Bool {
            store.state.isAllSelected(pinnedCount: pinnedPaths.count)
        }

        var body: some ToolbarContent {
            selectSortToolbar(
                isSelecting: store.isSelecting,
                isAllSelected: isAllSelected,
                isSelectAvailable: isSelectAvailable,
                isGridView: isGridView,
                onSelectModeToggled: { store.send(.selectModeToggled) },
                onSelectAllToggled: {
                    store.send(isAllSelected ? .deselectAllTapped : .selectAllTapped(pinnedPaths: pinnedPaths))
                },
                onCancel: { store.send(.selectModeToggled) },
                onToggleViewMode: onToggleViewMode
            ) {
                Button(action: onSort) {
                    Label { Text(L10n.Common.sort) } icon: { IconKit.sort }
                }
            }
        }
    }
#endif
