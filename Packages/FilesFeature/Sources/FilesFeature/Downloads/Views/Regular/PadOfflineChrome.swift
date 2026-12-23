#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesClient
    import FilesSettings
    import FilesSupport
    import Localization
    import SwiftUI

    struct PadOfflineChrome: ViewModifier {
        let store: StoreOf<OfflineTabFeature>
        let offlineStore: StoreOf<OfflineManageFeature>
        let pinned: [OfflinePinnedRootUsage]
        let isGrid: Bool

        private var isAllSelected: Bool {
            store.state.isAllSelected(pinnedCount: pinned.count)
        }

        func body(content: Content) -> some View {
            content.modifier(PadSelectChrome(
                isSelecting: store.isSelecting,
                isAllSelected: isAllSelected,
                canSelect: !store.downloads.isEmpty || !offlineStore.isEmpty,
                isBarShown: store.isSelecting && store.selectedCount > 0,
                onToggle: { store.send(.selectModeToggled, animation: DSMotion.selectModeStep) },
                onSelectAll: {
                    store.send(
                        isAllSelected
                            ? .deselectAllButtonTapped
                            : .selectAllButtonTapped(pinnedPaths: pinned.map(\.root.path))
                    )
                },
                grid: PadGridControls(
                    isGrid: isGrid,
                    onToggle: { store.send(.preferenceToggled($0, $1)) },
                    sort: SortMenu(
                        options: OfflineTabFeature.SortOption.allCases,
                        directions: SortDirection.allCases,
                        sortOption: store.sortOption,
                        sortDirection: store.sortDirection,
                        optionTitle: { $0.title },
                        directionTitle: { $0.title },
                        onSelectOption: { store.send(
                            .sortChanged($0, store.sortDirection),
                            animation: DSMotion.listChange
                        ) },
                        onSelectDirection: { store.send(
                            .sortChanged(store.sortOption, $0),
                            animation: DSMotion.listChange
                        ) },
                        icon: IconKit.sort
                    )
                )
            ) { selectionBar })
        }

        @ViewBuilder
        private var selectionBar: some View {
            if store.state.canShareSelection(pinned) {
                PadSelectionBarItem(L10n.Common.share, IconKit.share) {
                    store.send(store.state.selectionShare(pinned))
                }
            }
            if store.selectedCount > 0 {
                PadSelectionBarItem(L10n.Common.remove, OfflineBulkAction.remove.icon, role: .destructive) {
                    store.send(.bulkDeleteButtonTapped)
                }
                .accessibilityIdentifier(AccessibilityIdentifiers.Offline.removeSelection)
            }
        }
    }
#endif
