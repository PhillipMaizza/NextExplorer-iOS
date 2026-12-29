#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSupport
    import FilesTransfers
    import Localization
    import SwiftUI

    struct RegularBrowseToolbar: ToolbarContent {
        let store: StoreOf<BrowseFeature>
        let uploads: Binding<UploadPicker?>
        let isGrid: Bool
        @Environment(\.screen) private var screen

        var body: some ToolbarContent {
            PadSelectToolbar(
                isSelecting: store.isSelecting,
                isAllSelected: store.isAllSelected,
                canSelect: store.canSelectItems,
                onToggle: toggleSelectMode,
                onSelectAll: { store.send(store.isAllSelected ? .deselectAllButtonTapped : .selectAllButtonTapped) }
            )
            if !store.isSelecting {
                if screen != .padPortrait || !store.isSearching {
                    PadToolbarSpacer()
                    PadViewModeToolbar(controls: PadGridControls(
                        isGrid: isGrid,
                        onToggle: { store.send(.preferenceToggled($0, $1)) },
                        sort: SortMenu(
                            options: SortOption.allCases,
                            directions: SortDirection.allCases,
                            sortOption: store.sortOption,
                            sortDirection: store.sortDirection,
                            optionTitle: { $0.title },
                            directionTitle: { $0.title },
                            onSelectOption: { store.send(.sortOptionChanged($0), animation: DSMotion.listChange) },
                            onSelectDirection: { store.send(.sortDirectionChanged($0), animation: DSMotion.listChange)
                            },
                            icon: IconKit.sort
                        )
                    ))
                }
                if store.canUploadHere {
                    PadToolbarSpacer()
                    ToolbarItem(placement: .topBarTrailing) {
                        UploadSourceMenu(
                            label: { Label { Text(L10n.Uploads.menuTitle) } icon: { IconKit.upload } },
                            leadingActions: { EmptyView() },
                            picker: uploads
                        )
                        .accessibilityIdentifier(AccessibilityIdentifiers.Browse.uploadMenu)
                        .tint(Color.regularChromeText)
                    }
                }
                if store.createAvailability.canCreateFolder || store.createAvailability.canCreateFile {
                    PadToolbarSpacer()
                    ToolbarItem(placement: .topBarTrailing) {
                        newMenu
                            .tint(Color.regularChromeText)
                    }
                }
            }
        }

        private var newMenu: some View {
            Menu {
                if store.createAvailability.canCreateFolder {
                    Button { store.send(.newFolderButtonTapped) } label: {
                        Label { Text(L10n.Browse.actionNewFolder) } icon: { IconKit.folder }
                    }
                }
                if store.createAvailability.canCreateFile {
                    Button { store.send(.newFileButtonTapped) } label: {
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
