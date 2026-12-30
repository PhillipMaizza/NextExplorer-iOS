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
        let isCrowded: Bool

        var body: some ToolbarContent {
            PadSelectToolbar(
                isSelecting: store.isSelecting,
                isAllSelected: store.isAllSelected,
                canSelect: store.canSelectItems && !isCrowded,
                onToggle: toggleSelectMode,
                onSelectAll: { store.send(store.isAllSelected ? .deselectAllButtonTapped : .selectAllButtonTapped) }
            )
            if !store.isSelecting {
                PadToolbarSpacer()
                PadViewModeToolbar(controls: PadGridControls(
                    isGrid: isGrid,
                    onToggle: { store.send(.preferenceToggled($0, $1)) },
                    sort: isCrowded ? nil : sortMenu(isTitled: false)
                ))
                if isCrowded, hasFoldedActions {
                    PadToolbarSpacer()
                    ToolbarItem(placement: .topBarTrailing) {
                        moreMenu
                            .tint(Color.regularChromeText)
                    }
                } else {
                    if store.canUploadHere {
                        PadToolbarSpacer()
                        ToolbarItem(placement: .topBarTrailing) {
                            uploadMenu
                                .tint(Color.regularChromeText)
                        }
                    }
                    if canCreate {
                        PadToolbarSpacer()
                        ToolbarItem(placement: .topBarTrailing) {
                            newMenu
                                .tint(Color.regularChromeText)
                        }
                    }
                }
            }
        }

        private var canCreate: Bool {
            store.createAvailability.canCreateFolder || store.createAvailability.canCreateFile
        }

        private func sortMenu(isTitled: Bool) -> some View {
            SortMenu(
                options: SortOption.allCases,
                directions: SortDirection.allCases,
                sortOption: store.sortOption,
                sortDirection: store.sortDirection,
                optionTitle: { $0.title },
                directionTitle: { $0.title },
                onSelectOption: { store.send(.sortOptionChanged($0), animation: DSMotion.listChange) },
                onSelectDirection: { store.send(.sortDirectionChanged($0), animation: DSMotion.listChange) },
                isTitled: isTitled
            )
        }

        private var hasFoldedActions: Bool {
            store.canSelectItems || isGrid || store.canUploadHere || canCreate
        }

        private var moreMenu: some View {
            Menu {
                if store.canSelectItems {
                    Button(action: toggleSelectMode) {
                        Label { Text(L10n.Common.select) } icon: { IconKit.checkmark }
                    }
                }
                if isGrid {
                    sortMenu(isTitled: true)
                }
                if store.canUploadHere {
                    uploadMenu
                }
                createButtons
            } label: {
                Label { Text(L10n.Common.more) } icon: { IconKit.ellipsis }
            }
        }

        private var uploadMenu: some View {
            UploadSourceMenu(
                label: { Label { Text(L10n.Uploads.menuTitle) } icon: { IconKit.upload } },
                leadingActions: { EmptyView() },
                picker: uploads
            )
            .accessibilityIdentifier(AccessibilityIdentifiers.Browse.uploadMenu)
        }

        private var newMenu: some View {
            Menu { createButtons } label: {
                Label { Text(L10n.Browse.actionNewFolder) } icon: { IconKit.plus }
            }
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

        private func toggleSelectMode() {
            store.send(.selectModeToggled, animation: DSMotion.selectModeStep)
        }
    }
#endif
