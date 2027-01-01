#if os(iOS)
    import ComposableArchitecture
    import DesignSystem
    import FilesSupport
    import Localization
    import SwiftUI

    struct OfflineCompactToolbar: ToolbarContent {
        let store: StoreOf<OfflineTabFeature>
        let hasItems: Bool
        let pinnedPaths: [String]
        let isGridView: Bool
        let onSort: () -> Void
        let onToggleViewMode: () -> Void

        private var isAllSelected: Bool {
            store.state.isAllSelected(pinnedCount: pinnedPaths.count)
        }

        var body: some ToolbarContent {
            selectSortToolbar(
                SelectSortState(
                    isSelecting: store.isSelecting,
                    isAllSelected: isAllSelected,
                    menuItems: hasItems ? [.select, .sort, .viewMode] : [],
                    isGridView: isGridView
                ),
                actions: SelectSortActions(
                    toggleSelectMode: { store.send(.selectModeToggled) },
                    toggleSelectAll: {
                        store.send(
                            isAllSelected
                                ? .deselectAllButtonTapped
                                : .selectAllButtonTapped(pinnedPaths: pinnedPaths)
                        )
                    },
                    toggleViewMode: onToggleViewMode
                )
            ) {
                Button(action: onSort) {
                    Label { Text(L10n.Common.sort) } icon: { IconKit.sort }
                }
            }
        }
    }

    struct OfflineSortSheet: ViewModifier {
        let store: StoreOf<OfflineTabFeature>
        @Binding var isPresented: Bool

        func body(content: Content) -> some View {
            content.dsSheet(isPresented: $isPresented) {
                SortSheet(
                    options: OfflineTabFeature.SortOption.allCases,
                    sortOption: store.sortOption,
                    sortDirection: store.sortDirection,
                    onSelectOption: { store.send(.sortChanged($0, store.sortDirection), animation: DSMotion.listChange)
                    },
                    onSelectDirection: { store.send(.sortChanged(store.sortOption, $0), animation: DSMotion.listChange)
                    },
                    onDismiss: { isPresented = false }
                )
            }
        }
    }

    private struct OfflineCompactToolbarPreview: View {
        let isGridView: Bool

        var body: some View {
            NavigationStack {
                Color.clear
                    .toolbar {
                        OfflineCompactToolbar(
                            store: Store(initialState: OfflineTabFeature.State()) { OfflineTabFeature() },
                            hasItems: true,
                            pinnedPaths: [],
                            isGridView: isGridView,
                            onSort: {},
                            onToggleViewMode: {}
                        )
                    }
            }
        }
    }

    #Preview("List") {
        OfflineCompactToolbarPreview(isGridView: false)
    }

    #Preview("Grid, dark") {
        OfflineCompactToolbarPreview(isGridView: true)
            .preferredColorScheme(.dark)
    }
#endif
