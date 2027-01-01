#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSupport
    import FilesTransfers
    import Localization
    import SwiftUI

    struct BrowseCompactToolbar: ToolbarContent {
        let store: StoreOf<BrowseFeature>
        let viewMode: BrowseViewMode
        let showsTrash: Bool
        let shouldKeepClipboard: Bool
        let uploads: Binding<UploadPicker?>
        let onToggleViewMode: () -> Void

        @Environment(\.isRegularLayout) private var isRegularLayout

        private var launchFolderItem: FileItem? {
            store.directoryPath.isEmpty || store.shouldShowDeviceContent ? nil : store.state.folderItem(now: .now)
        }

        private var menuItems: MoreMenuItems {
            var items: MoreMenuItems = store.clipboard != nil && !store.directoryPath.isEmpty ? .clipboard : []
            if launchFolderItem != nil {
                items.insert(.launchFolder)
            }
            guard !store.items.isEmpty else { return items }
            items.insert(.viewMode)
            if viewMode != .table {
                items.insert(.sort)
            }
            if !store.isSearching, store.canSelectItems, viewMode != .table {
                items.insert(.select)
            }
            return items
        }

        var body: some ToolbarContent {
            if !isRegularLayout {
                selectSortToolbar(
                    SelectSortState(
                        isSelecting: store.isSelecting,
                        isAllSelected: store.isAllSelected,
                        menuItems: menuItems,
                        isGridView: viewMode == .grid
                    ),
                    actions: SelectSortActions(
                        toggleSelectMode: { store.send(.selectModeToggled) },
                        toggleSelectAll: { store.send(
                            store.isAllSelected
                                ? .deselectAllButtonTapped
                                : .selectAllButtonTapped
                        ) },
                        toggleViewMode: onToggleViewMode,
                        trash: showsTrash ? { store.send(.trashButtonTapped) } : nil
                    ),
                    extraMenuItems: {
                        if let folder = launchFolderItem {
                            LaunchFolderMenuButton(
                                toggle: LaunchFolderToggle(isLaunchFolder: store.launchFolder == folder.id),
                                onToggle: { store.send(.launchFolderToggled(folder)) }
                            )
                        }
                    },
                    clipboardMenu: {
                        if store.isClipboardMenuShown {
                            BrowseClipboardMenu(
                                pasteTitle: store.pasteActionTitle,
                                canPaste: store.canPasteHere,
                                onPaste: {
                                    store.send(
                                        .pasteButtonTapped(keepItemsAfterCopy: shouldKeepClipboard),
                                        animation: DSMotion.listDiff
                                    )
                                },
                                onClear: { store.send(.clipboardCleared, animation: DSMotion.listDiff) }
                            )
                        }
                    }
                ) {
                    SortMenu(
                        options: SortOption.allCases,
                        sortOption: store.sortOption,
                        sortDirection: store.sortDirection,
                        onSelectOption: { store.send(.sortOptionChanged($0), animation: DSMotion.listChange) },
                        onSelectDirection: { store.send(.sortDirectionChanged($0), animation: DSMotion.listChange) }
                    )
                }
            }
            if !isRegularLayout, !store.isSelecting, store.canAddHere {
                if #available(iOS 26.0, *) {
                    ToolbarSpacer(.fixed, placement: .topBarTrailing)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    BrowseUploadMenu(
                        store: store,
                        picker: uploads
                    )
                }
            }
        }
    }
#endif
