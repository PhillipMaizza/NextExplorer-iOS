#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesClient
    import FilesSettings
    import FilesSupport
    import Localization
    import SwiftUI

    /// Right click in the table: the clicked rows' actions, or the folder's own (new folder,
    /// upload) on empty space. Paste Here joins every variant while something is staged, so
    /// a full window still has somewhere to paste.
    struct MacBrowseTableContextMenu<RowActions: View>: View {
        let store: StoreOf<BrowseFeature>
        let ids: Set<FileItem.ID>
        let shouldKeepClipboard: Bool
        @Binding var isFilesPickerPresented: Bool
        @ViewBuilder let fileActions: (FileItem) -> RowActions

        var body: some View {
            let items = store.displayedItems.filter { ids.contains($0.id) }
            if items.isEmpty {
                if !store.shouldShowDeviceContent, let folder = store.state.folderItem(now: .now) {
                    folderActions(folder)
                }
                if !store.directoryPath.isEmpty, store.canCreateFolderHere {
                    Button { store.send(.newFolderButtonTapped) } label: {
                        Label { Text(L10n.Browse.actionNewFolder) } icon: { MenuIcon.newFolder.image }
                    }
                    .tint(.primaryDS)
                    .regularMenuShortcut(BrowseShortcut.newFolder)
                }
                if !store.directoryPath.isEmpty, store.canCreateFileHere {
                    Button { store.send(.newFileButtonTapped) } label: {
                        Label { Text(L10n.Browse.actionNewFile) } icon: { MenuIcon.newFile.image }
                    }
                    .tint(.primaryDS)
                    .regularMenuShortcut(BrowseShortcut.newFile)
                }
                if store.canUploadHere {
                    Button { isFilesPickerPresented = true } label: {
                        Label { Text(L10n.Uploads.actionUploadFromFiles) } icon: { MenuIcon.upload.image }
                    }
                    .tint(.primaryDS)
                }
            } else if items.count == 1, let item = items.first {
                fileActions(item)
                if item.isDirectory, store.state.canPaste(into: item.id) {
                    MenuAction(L10n.Browse.actionPasteIntoFolder, MenuIcon.paste.image) {
                        store.send(
                            .pasteIntoButtonTapped(item, keepItemsAfterCopy: shouldKeepClipboard),
                            animation: DSMotion.listDiff
                        )
                    }
                }
            } else {
                Section {
                    if actions(items).canCopy {
                        MenuAction(L10n.Browse.actionCopy, MenuIcon.copy.image) {
                            store.send(.tableSelectionChanged(ids))
                            store.send(.copySelectionButtonTapped, animation: DSMotion.listDiff)
                        }
                        .regularMenuShortcut(KeyboardShortcut("c"))
                    }
                    if actions(items).canDuplicate {
                        MenuAction(L10n.Browse.actionDuplicate, MenuIcon.duplicate.image) {
                            store.send(.tableSelectionChanged(ids))
                            store.send(.duplicateSelectionButtonTapped, animation: DSMotion.listDiff)
                        }
                        .regularMenuShortcut(KeyboardShortcut("d"))
                    }
                    if actions(items).canMove {
                        MenuAction(L10n.Browse.actionCut, MenuIcon.cut.image) {
                            store.send(.tableSelectionChanged(ids))
                            store.send(.cutSelectionButtonTapped, animation: DSMotion.listDiff)
                        }
                        .regularMenuShortcut(KeyboardShortcut("x"))
                    }
                    if actions(items).canMove {
                        MenuAction(L10n.Browse.actionMoveTo, MenuIcon.move.image) {
                            store.send(.tableSelectionChanged(ids))
                            store.send(.bulkMoveButtonTapped, animation: DSMotion.listDiff)
                        }
                    }
                    if actions(items).canCopy {
                        MenuAction(L10n.Browse.actionCopyTo, MenuIcon.copyTo.image) {
                            store.send(.tableSelectionChanged(ids))
                            store.send(.copySelectionToButtonTapped)
                        }
                    }
                    if actions(items).canCompress {
                        MenuAction(L10n.Browse.actionCompress, MenuIcon.compress.image) {
                            store.send(.tableSelectionChanged(ids))
                            store.send(.compressSelectionButtonTapped)
                        }
                    }
                }
                Section {
                    // Select mode's bulk bar is iOS only, so the Mac's several row actions live here.
                    if actions(items).canDownload {
                        MenuAction(L10n.Browse.actionDownload, MenuIcon.download.image) {
                            store.send(.tableSelectionChanged(ids))
                            store.send(.bulkDownloadButtonTapped)
                        }
                    }
                    offlineAction(items, removals: false)
                    favoriteAction(items, removals: false)
                }
                Section {
                    offlineAction(items, removals: true)
                    favoriteAction(items, removals: true)
                    if actions(items).canDelete {
                        RemovableMenuButton(
                            title: L10n.Browse.actionDelete,
                            icon: MenuIcon.delete.image,
                            isRemoval: true
                        ) {
                            store.send(.tableSelectionChanged(ids))
                            store.send(.deleteSelectionButtonTapped)
                        }
                        .regularMenuShortcut(KeyboardShortcut(.delete))
                    }
                }
            }
            if store.isClipboardMenuShown {
                Section {
                    BrowsePasteMenu(
                        canPaste: store.canPasteHere,
                        onPaste: {
                            store.send(
                                .pasteButtonTapped(keepItemsAfterCopy: shouldKeepClipboard),
                                animation: DSMotion.listDiff
                            )
                        },
                        onClear: { store.send(.clipboardCleared, animation: DSMotion.listDiff) }
                    )
                    .tint(.primaryDS)
                }
            }
        }

        @ViewBuilder
        private func folderActions(_ folder: FileItem) -> some View {
            Section {
                Button { store.send(.inspector(.infoButtonTapped(folder))) } label: {
                    Label { Text(L10n.Browse.actionGetInfo) } icon: { MenuIcon.getInfo.image }
                }
                .tint(.primaryDS)
            }
            Section {
                let favorite = FavoriteToggle(isFavorite: store.favoritePaths.contains(folder.id))
                RemovableMenuButton(
                    title: favorite.title,
                    icon: favorite.menuIcon,
                    isRemoval: false
                ) {
                    store.send(.favoriteToggleButtonTapped(folder))
                }
                .disabled(!store.hasLoadedFavorites)
            }
        }

        private func actions(_ items: some Collection<FileItem>) -> FileItemActions {
            store.state.actions(for: Array(items))
        }

        @ViewBuilder
        private func offlineAction(_ items: some Collection<FileItem>, removals: Bool) -> some View {
            let action = OfflineBulkAction.resolve(selectedIDs: items.map(\.id), offlineIDs: store.offlineItemIDs)
            if action == .remove || actions(items).canKeepOffline, (action == .remove) == removals {
                RemovableMenuButton(
                    title: action?.title ?? L10n.Browse.actionAvailableOffline,
                    icon: action?.icon ?? MenuIcon.keepOffline.image,
                    isRemoval: removals
                ) {
                    store.send(.tableSelectionChanged(ids))
                    store.send(.bulkOfflineButtonTapped)
                }
                .disabled(action == nil)
            }
        }

        @ViewBuilder
        private func favoriteAction(_ items: some Collection<FileItem>, removals: Bool) -> some View {
            let isAllFavorite = items.allSatisfy { store.favoritePaths.contains($0.id) }
            if items.allSatisfy(\.isDirectory), isAllFavorite == removals {
                let favorite = FavoriteToggle(isFavorite: removals)
                RemovableMenuButton(
                    title: favorite.title,
                    icon: favorite.menuIcon,
                    isRemoval: false
                ) {
                    store.send(.tableSelectionChanged(ids))
                    store.send(.bulkFavoriteButtonTapped)
                }
                .disabled(!store.hasLoadedFavorites)
            }
        }
    }

    @MainActor
    extension BrowseKeyboardActions {
        init(store: StoreOf<BrowseFeature>, shouldKeepClipboard: Bool, open: @escaping (FileItem) -> Void) {
            let canPaste = store.clipboard != nil && !store.directoryPath.isEmpty
            let selected = store.state.actions(for: store.selectedItems)
            self.init(
                cut: selected.canMove ? { store.send(.cutSelectionButtonTapped) } : nil,
                copy: { store.send(.copySelectionButtonTapped) },
                duplicate: selected.canDuplicate
                    ? { store.send(.duplicateSelectionButtonTapped, animation: DSMotion.listDiff) }
                    : nil,
                undo: store.undoStack.isEmpty ? nil : { store.send(.undoButtonTapped, animation: DSMotion.listDiff) },
                paste: {
                    guard canPaste else { return }
                    store.send(
                        .pasteButtonTapped(keepItemsAfterCopy: shouldKeepClipboard),
                        animation: DSMotion.listDiff
                    )
                },
                delete: selected.canDelete ? { store.send(.deleteSelectionButtonTapped) } : nil,
                rename: { store.send(.renameSelectionButtonTapped) },
                selectAll: { store.send(.tableSelectionChanged(Set(store.displayedItems.map(\.id)))) },
                getInfo: { store.send(.infoSelectionButtonTapped) },
                canPaste: canPaste,
                open: !store.isPersonalSpaceSelected && store.singleSelectedItem == nil
                    ? nil
                    : {
                        if store.isPersonalSpaceSelected {
                            store.send(.personalSpaceButtonTapped)
                            return
                        }
                        guard let item = store.singleSelectedItem else { return }
                        open(item)
                    },
                copyPath: {
                    let paths = store.displayedItems.filter { store.selectedItemIDs.contains($0.id) }.map(\.id)
                    guard !paths.isEmpty else { return }
                    PlatformPasteboard.copy(paths.joined(separator: "\n"))
                },
                redo: store.redoStack.isEmpty ? nil : { store.send(.redoButtonTapped, animation: DSMotion.listDiff) }
            )
        }
    }

    #Preview("Table menu") {
        Menu(L10n.Common.more) {
            MacBrowseTableContextMenu(
                store: Store(initialState: .preview(items: browsePreviewItems)) { BrowseFeature() },
                ids: [browsePreviewItems[0].id],
                shouldKeepClipboard: false,
                isFilesPickerPresented: .constant(false)
            ) { _ in EmptyView() }
        }
        .padding()
    }
#endif
