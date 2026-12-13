#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSettings
    import FilesSupport
    import Localization
    import SwiftUI

    struct PadOfflineChrome: ViewModifier {
        let store: StoreOf<OfflineTabFeature>
        let offlineStore: StoreOf<OfflineManageFeature>
        let pinnedPaths: [String]
        @Binding var isGrid: Bool

        private var isAllSelected: Bool {
            store.state.isAllSelected(pinnedCount: pinnedPaths.count)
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
                            : .selectAllButtonTapped(pinnedPaths: pinnedPaths)
                    )
                },
                grid: PadGridControls(
                    isGrid: $isGrid,
                    onToggle: { store.send(.preferenceToggled($0, $1)) },
                    sort: SortMenu(
                        options: OfflineTabFeature.SortOption.allCases,
                        directions: BrowseFeature.SortDirection.allCases,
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
                        icon: IconKit.regularToolbarSort
                    )
                )
            ) { selectionBar })
        }

        @ViewBuilder
        private var selectionBar: some View {
            let selectedPinned = store.state.selectedPinnedPaths(among: pinnedPaths)
            let urls = store.selectedDownloadURLs
            if !selectedPinned.isEmpty {
                PadSelectionBarItem(
                    OfflineBulkAction.remove.title,
                    OfflineBulkAction.remove.icon
                ) {
                    offlineStore.send(.removeSelectionButtonTapped(paths: selectedPinned))
                }
                .accessibilityIdentifier(AccessibilityIdentifiers.Offline.removeSelection)
            }
            if !urls.isEmpty {
                ShareLink(items: urls) {
                    PadSelectionBarLabel(title: L10n.Common.share, icon: IconKit.share)
                }
                .buttonStyle(.plain)
                PadSelectionBarItem(L10n.Common.delete, IconKit.delete, role: .destructive) {
                    store.send(.bulkDeleteButtonTapped)
                }
            }
        }
    }
#endif
