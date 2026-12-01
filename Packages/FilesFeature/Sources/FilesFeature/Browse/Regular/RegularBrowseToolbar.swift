#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    struct RegularBrowseToolbar: ToolbarContent {
        let store: StoreOf<BrowseFeature>
        let uploads: UploadPickerBindings
        @Binding var isGrid: Bool

        private var isAllSelected: Bool {
            store.hasDisplayedItems && store.selectedItems.count == store.displayedItemCount
        }

        var body: some ToolbarContent {
            PadSelectToolbar(
                isSelecting: store.isSelecting,
                isAllSelected: isAllSelected,
                canSelect: store.canSelectItems && !store.isSearching,
                onToggle: toggleSelectMode,
                onSelectAll: { store.send(isAllSelected ? .deselectAllTapped : .selectAllTapped) }
            )
            if !store.isSelecting {
                PadToolbarSpacer()
                PadViewModeToolbar(controls: PadGridControls(
                    isGrid: $isGrid,
                    onToggle: { store.send(.preferenceToggled($0, $1)) },
                    sort: SortMenu(
                        options: BrowseFeature.SortOption.allCases,
                        directions: BrowseFeature.SortDirection.allCases,
                        sortOption: store.sortOption,
                        sortDirection: store.sortDirection,
                        optionTitle: { $0.title },
                        directionTitle: { $0.title },
                        onSelectOption: { store.send(.sortOptionChanged($0), animation: DSMotion.listChange) },
                        onSelectDirection: { store.send(.sortDirectionChanged($0), animation: DSMotion.listChange) },
                        icon: IconKit.macToolbarSort
                    )
                ))
                if store.canUploadHere {
                    PadToolbarSpacer()
                    ToolbarItem(placement: .topBarTrailing) {
                        UploadSourceMenu(
                            label: { Label { Text(L10n.Uploads.menuTitle) } icon: { IconKit.upload } },
                            leadingActions: { EmptyView() },
                            isFilesPickerPresented: uploads.files,
                            isPhotosPickerPresented: uploads.photos,
                            isCameraPresented: uploads.camera,
                            isCameraDeniedAlertPresented: uploads.cameraDenied
                        )
                        .accessibilityIdentifier(AccessibilityIdentifiers.Browse.uploadMenu)
                        .tint(Color.macChromeText)
                    }
                }
                if store.createAvailability.canCreateFolder || store.createAvailability.canCreateFile {
                    PadToolbarSpacer()
                    ToolbarItem(placement: .topBarTrailing) {
                        newMenu
                            .tint(Color.macChromeText)
                    }
                }
            }
        }

        private var newMenu: some View {
            Menu {
                if store.createAvailability.canCreateFolder {
                    Button { store.send(.newFolderTapped) } label: {
                        Label { Text(L10n.Browse.actionNewFolder) } icon: { IconKit.folder }
                    }
                }
                if store.createAvailability.canCreateFile {
                    Button { store.send(.newFileTapped) } label: {
                        Label { Text(L10n.Browse.actionNewFile) } icon: { IconKit.newFile }
                    }
                }
            } label: {
                Label { Text(L10n.Browse.actionNewFolder) } icon: { IconKit.plus }
            }
        }

        private func toggleSelectMode() {
            store.send(.selectModeToggled, animation: DSMotion.selectModeStep)
        }
    }
#endif
