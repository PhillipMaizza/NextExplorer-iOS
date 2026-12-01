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
                OfflineSortButton(store: store)
            }
        }
    }

    private struct OfflineSortButton: View {
        let store: StoreOf<OfflineTabFeature>
        @State private var isPresented = false

        var body: some View {
            Button { isPresented = true } label: {
                Label { Text(L10n.Common.sort) } icon: { IconKit.sort }
            }
            .dsSheet(isPresented: $isPresented) {
                SortSheet(
                    options: OfflineTabFeature.SortOption.allCases,
                    directions: BrowseFeature.SortDirection.allCases,
                    sortOption: store.sortOption,
                    sortDirection: store.sortDirection,
                    optionIcon: { $0.icon },
                    optionTitle: { $0.title },
                    directionIcon: { $0.icon },
                    directionTitle: { $0.title },
                    onSelectOption: { store.send(.sortOptionChanged($0), animation: DSMotion.listChange) },
                    onSelectDirection: { store.send(.sortDirectionChanged($0), animation: DSMotion.listChange) },
                    onDismiss: { isPresented = false }
                )
            }
        }
    }
#endif
