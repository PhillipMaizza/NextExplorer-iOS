#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    struct BrowseCompactToolbar: ToolbarContent {
        let store: StoreOf<BrowseFeature>
        let isGridView: Bool
        let isTableView: Bool
        let showsTrash: Bool
        let shouldKeepClipboard: Bool
        let uploads: UploadPickerBindings
        let onToggleViewMode: () -> Void
        let onSort: () -> Void

        @Environment(\.isRegularLayout) private var isRegularLayout

        private var isPadTable: Bool {
            #if os(iOS)
                isRegularLayout
            #else
                false
            #endif
        }

        private var isAllSelected: Bool {
            store.hasDisplayedItems && store.selectedItems.count == store.displayedItemCount
        }

        private var menuItems: MoreMenuItems {
            var items: MoreMenuItems = store.clipboard != nil && !store.directoryPath.isEmpty ? .clipboard : []
            guard !store.items.isEmpty else { return items }
            items.insert(.viewMode)
            if !isTableView {
                items.insert(.sort)
            }
            if !store.isSearching, store.canSelectItems, !isTableView {
                items.insert(.select)
            }
            return items
        }

        var body: some ToolbarContent {
            if !isPadTable {
                selectSortToolbar(
                    SelectSortState(
                        isSelecting: store.isSelecting,
                        isAllSelected: isAllSelected,
                        menuItems: menuItems,
                        isGridView: isGridView
                    ),
                    actions: SelectSortActions(
                        toggleSelectMode: { store.send(.selectModeToggled) },
                        toggleSelectAll: { store.send(isAllSelected ? .deselectAllTapped : .selectAllTapped) },
                        toggleViewMode: onToggleViewMode,
                        trash: showsTrash ? { store.send(.trashTapped) } : nil
                    ),
                    clipboardMenu: {
                        BrowseClipboardMenu(store: store, shouldKeepClipboard: shouldKeepClipboard)
                    }
                ) {
                    Button(action: onSort) {
                        Label { Text(L10n.Common.sort) } icon: { IconKit.sort }
                    }
                }
            }
            if !isPadTable, !store.isSelecting, store.canAddHere {
                if #available(iOS 26.0, *) {
                    ToolbarSpacer(.fixed, placement: .topBarTrailing)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    BrowseUploadMenu(
                        store: store,
                        isFilesPickerPresented: uploads.files,
                        isPhotosPickerPresented: uploads.photos,
                        isCameraPresented: uploads.camera,
                        isCameraDeniedAlertPresented: uploads.cameraDenied
                    )
                }
            }
        }
    }
#endif
