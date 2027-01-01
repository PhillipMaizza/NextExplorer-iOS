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

        var body: some ToolbarContent {
            PadSelectToolbar(
                isSelecting: store.isSelecting,
                isAllSelected: store.isAllSelected,
                canSelect: false,
                onToggle: toggleSelectMode,
                onSelectAll: { store.send(store.isAllSelected ? .deselectAllButtonTapped : .selectAllButtonTapped) }
            )
            if !store.isSelecting {
                if store.canUploadHere || canCreate {
                    PadToolbarSpacer()
                    ToolbarItem(placement: .topBarTrailing) {
                        addMenu
                            .tint(Color.regularChromeText)
                    }
                }
                PadToolbarSpacer()
                PadMoreToolbar(
                    controls: PadGridControls(
                        isGrid: isGrid,
                        onToggle: { store.send(.preferenceToggled($0, $1)) },
                        sort: sortMenu
                    ),
                    onSelect: store.canSelectItems ? { toggleSelectMode() } : nil,
                    onShowInfo: store.canShowInspector ? { showInfo() } : nil
                )
            }
        }

        private var canCreate: Bool {
            store.createAvailability.canCreateFolder || store.createAvailability.canCreateFile
        }

        private var sortMenu: some View {
            SortMenu(
                options: SortOption.allCases,
                directions: SortDirection.allCases,
                sortOption: store.sortOption,
                sortDirection: store.sortDirection,
                optionTitle: { $0.title },
                directionTitle: { $0.title },
                onSelectOption: { store.send(.sortOptionChanged($0), animation: DSMotion.listChange) },
                onSelectDirection: { store.send(.sortDirectionChanged($0), animation: DSMotion.listChange) }
            )
        }

        private var addMenu: some View {
            UploadSourceMenu(
                label: { Label { Text(L10n.Uploads.menuTitle) } icon: { IconKit.plus } },
                leadingActions: { createButtons },
                shouldIncludeUploadSources: store.canUploadHere,
                picker: uploads
            )
            .accessibilityIdentifier(AccessibilityIdentifiers.Browse.uploadMenu)
        }

        @ViewBuilder
        private var createButtons: some View {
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
        }

        private func showInfo() {
            store.send(.infoSelectionButtonTapped)
        }

        private func toggleSelectMode() {
            store.send(.selectModeToggled, animation: DSMotion.selectModeStep)
        }
    }
#endif
