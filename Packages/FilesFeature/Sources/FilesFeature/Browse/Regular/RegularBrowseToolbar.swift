#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    struct RegularBrowseToolbar: ToolbarContent {
        let store: StoreOf<BrowseFeature>
        let uploads: UploadPickerBindings

        private var isAllSelected: Bool {
            store.hasDisplayedItems && store.selectedItems.count == store.displayedItemCount
        }

        var body: some ToolbarContent {
            if store.isSelecting {
                ToolbarItem(placement: .topBarLeading) {
                    Button(isAllSelected ? L10n.Select.deselectAll : L10n.Select.selectAll) {
                        store.send(isAllSelected ? .deselectAllTapped : .selectAllTapped)
                    }
                    .tint(Color.macChromeText)
                }
                PadToolbarSpacer(placement: .confirmationAction)
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.Common.done) { toggleSelectMode() }
                }
            } else {
                if store.canSelectItems, !store.isSearching {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(L10n.Common.select) { toggleSelectMode() }
                            .tint(Color.macChromeText)
                    }
                }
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

    struct PadInspectorToolbar: ToolbarContent {
        let store: StoreOf<BrowseFeature>

        var body: some ToolbarContent {
            if !store.isSelecting, store.isInspectorOpen || !store.directoryPath.isEmpty {
                PadToolbarSpacer()
                ToolbarItem(placement: .topBarTrailing) {
                    inspectorButton
                }
            }
        }

        private var inspectorButton: some View {
            Button {
                store.send(store.isInspectorOpen ? .infoDismissed : .infoSelectionTapped)
            } label: {
                Label {
                    Text(store.isInspectorOpen ? L10n.Menu.hideInspector : L10n.Browse.actionGetInfo)
                } icon: {
                    IconKit.macToolbarInspector
                }
            }
            .tint(store.isInspectorOpen ? Color.accent : Color.macChromeText)
        }
    }

    struct PadToolbarSpacer: ToolbarContent {
        var placement: ToolbarItemPlacement = .topBarTrailing

        var body: some ToolbarContent {
            if #available(iOS 26.0, *) {
                ToolbarSpacer(.fixed, placement: placement)
            }
        }
    }
#endif
