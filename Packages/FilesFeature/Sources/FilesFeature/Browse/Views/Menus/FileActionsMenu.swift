import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSettings
import FilesSupport
import FilesTransfers
import Localization
import SwiftUI
#if os(macOS)
    import AppKit
    import FilesPreview
#endif

/// The `…` / long press action menu for one file or folder, shared by the Browse list rows and
/// grid cells. Sends straight into `BrowseFeature`; the one piece of view local state it can't
/// own (the share sheet target) is handed back through `onShare`.
struct FileActionsMenu: View {
    let store: StoreOf<BrowseFeature>
    let item: FileItem
    let onShare: (FileItem) -> Void
    /// Where a failed Mac "Open With" reports, since the menu has closed by then.
    var onOpenWithFailed: @MainActor @Sendable (String) -> Void = { _ in }

    #if os(iOS)
        @Environment(\.isRegularLayout) private var isRegularLayout
    #endif

    var actions: FileItemActions {
        store.state.actions(for: item)
    }

    var body: some View {
        #if os(macOS)
            // Finder's context menu starts with Open: the folder, or the in app preview.
            Section {
                MenuAction(L10n.Browse.open, MenuIcon.open(isDirectory: item.isDirectory).image) {
                    store.send(.rowButtonTapped(item))
                }
                .regularMenuShortcut("o")
                previewAction
                if !item.isDirectory, actions.canExport {
                    MacOpenWithMenuItems(item: item, serverURL: store.serverURL, onFailure: onOpenWithFailed)
                }
            }
        #endif
        // Explicit `.tint`: the Browse tree runs under `.tint(Color.accent)`, which would
        // otherwise cascade into the menu and color every icon/label gold instead of the
        // system's normal label color: only removals and Delete stand out, in red.
        // Device content offers only actions on kept files.
        #if os(macOS)
            groupedActions
        #elseif os(iOS)
            if isRegularLayout {
                groupedActions
            } else {
                shortActions
            }
        #endif
    }

    @ViewBuilder
    private var groupedActions: some View {
        Section { aboutActions }
        Section { editActions }
        #if os(macOS)
            Section {
                sendActions
                keepActions(removals: false)
            }
            if actions.canCompress {
                Section { archiveActions }
            }
        #elseif os(iOS)
            Section { sendActions }
            Section { keepActions(removals: false) }
        #endif
        Section {
            keepActions(removals: true)
            deleteAction
        }
    }

    @ViewBuilder
    var previewAction: some View {
        if store.state.canOpenInOfficeEditor(item) {
            MenuAction(L10n.Browse.actionPreview, MenuIcon.preview.image) {
                store.send(.preview(.previewWithoutEditorButtonTapped(item)))
            }
        }
    }

    @ViewBuilder
    private var aboutActions: some View {
        #if os(iOS)
            previewAction
        #endif
        getInfoAction
        #if os(macOS)
            if isGetInfoAvailable, !store.shouldShowDeviceContent {
                BrowseVersionsMenu(store: store, item: item)
                    .tint(.primaryDS)
            }
            renameAction
        #elseif os(iOS)
            versionsAction
        #endif
        permissionsAction
        openInBrowserAction
    }

    @ViewBuilder
    var getInfoAction: some View {
        if isGetInfoAvailable, !store.shouldShowDeviceContent {
            MenuAction(L10n.Browse.actionGetInfo, MenuIcon.getInfo.image) {
                store.send(.inspector(.infoButtonTapped(item)))
            }
            .regularMenuShortcut("i")
        }
    }

    #if os(iOS)
        @ViewBuilder
        var versionsAction: some View {
            if isGetInfoAvailable, !store.shouldShowDeviceContent, store.isVersionsEnabled, !item.isDirectory {
                MenuAction(L10n.Browse.actionVersions, MenuIcon.versions.image) {
                    if isRegularLayout {
                        store.send(.inspector(.infoButtonTapped(item)))
                        store.send(.inspectorVersions(.revealRequested(item.id)))
                    } else {
                        store.send(.versionsButtonTapped(item))
                    }
                }
            }
        }
    #endif

    @ViewBuilder
    var permissionsAction: some View {
        if actions.canEditPermissions {
            MenuAction(L10n.Browse.actionPermissions, MenuIcon.permissions.image) {
                store.send(.permissionsButtonTapped(item))
            }
        }
    }

    @ViewBuilder
    var openInBrowserAction: some View {
        if item.isHTML, !store.shouldShowDeviceContent {
            MenuAction(L10n.Browse.actionOpenInBrowser, MenuIcon.openInBrowser.image) {
                store.send(.preview(.openInBrowserButtonTapped(item)))
            }
        }
    }

    @ViewBuilder
    var refreshSizeAction: some View {
        if store.state.offersFolderSizeRefresh(item) {
            MenuAction(L10n.Browse.actionRefreshSize, MenuIcon.refresh.image) {
                store.send(.folderSizeRefreshButtonTapped(item.id))
            }
        }
    }

    @ViewBuilder
    private var editActions: some View {
        refreshSizeAction
        #if os(iOS)
            renameAction
            if actions.canCompress {
                archiveActions
            }
        #endif
        if actions.canCopy {
            copyAction
            #if os(macOS)
                if actions.canDuplicate {
                    MenuAction(L10n.Browse.actionDuplicate, MenuIcon.duplicate.image) {
                        store.send(.tableSelectionChanged([item.id]))
                        store.send(.duplicateSelectionButtonTapped, animation: DSMotion.listDiff)
                    }
                    .regularMenuShortcut("d")
                }
                if actions.canMove, isInListing {
                    MenuAction(L10n.Browse.actionCut, MenuIcon.cut.image) {
                        store.send(.tableSelectionChanged([item.id]))
                        store.send(.cutSelectionButtonTapped, animation: DSMotion.listDiff)
                    }
                    .regularMenuShortcut("x")
                }
            #endif
            moveAction
            copyToAction
        }
    }

    var copyAction: some View {
        MenuAction(L10n.Browse.actionCopy, MenuIcon.copy.image) {
            store.send(.copyButtonTapped(item), animation: DSMotion.listDiff)
        }
        .regularMenuShortcut("c")
    }

    @ViewBuilder
    var moveAction: some View {
        if actions.canMove {
            MenuAction(MoveActionStyle.title, MenuIcon.move.image) {
                store.send(.moveButtonTapped(item), animation: DSMotion.listDiff)
            }
        }
    }

    var copyToAction: some View {
        MenuAction(L10n.Browse.actionCopyTo, MenuIcon.copyTo.image) {
            store.send(.copyToButtonTapped(item))
        }
    }

    @ViewBuilder
    var deleteAction: some View {
        if actions.canDelete {
            RemovableMenuButton(title: L10n.Browse.actionDelete, icon: MenuIcon.delete.image, isRemoval: true) {
                store.send(.deleteButtonTapped(item))
            }
            .regularMenuShortcut(.delete)
        }
    }

    @ViewBuilder
    var renameAction: some View {
        if actions.canRename {
            MenuAction(L10n.Browse.actionRename, MenuIcon.rename.image) {
                store.send(.renameButtonTapped(item))
            }
        }
    }

    private static var shouldSaveKeptCopyLocally: Bool {
        #if os(macOS)
            true
        #elseif os(iOS)
            false
        #endif
    }

    /// On device content only a kept file can be saved or shared, from its copy on the device.
    private var isKept: Bool {
        store.offlineItemIDs.contains(item.id) || store.searchOnDeviceIDs.contains(item.id)
    }

    @ViewBuilder
    var sendActions: some View {
        #if os(macOS)
            if store.shouldShowDeviceContent, isKept, !item.isDirectory {
                MacLocalFileMenuItems(
                    perform: MacLocalFileAction.performer(resolving: store.state.keptCopy(of: item))
                )
            }
        #endif
        if actions.canDownload, SaveActionStyle.isAvailable(for: item.isDirectory),
           !store.shouldShowDeviceContent || (isKept && !Self.shouldSaveKeptCopyLocally)
        {
            MenuAction(SaveActionStyle.title, MenuIcon.download.image) {
                store.send(.downloadButtonTapped(item))
            }
        }
        if store.shouldShowDeviceContent {
            if isKept, !item.isDirectory, BrowseFeature.State.canShareKeptFiles {
                MenuAction(L10n.PreviewToolbar.share, MenuIcon.systemShare.image) {
                    store.send(.keptShareButtonTapped([item]))
                }
            }
        } else if actions.canShare {
            MenuAction(L10n.Browse.actionShare, MenuIcon.shareLink.image) {
                onShare(item)
            }
        }
    }

    /// Available Offline and Favorites. Taking an item off either reads as a removal: red, like Delete.
    @ViewBuilder
    private func keepActions(removals: Bool) -> some View {
        offlineAction(removals: removals)
        folderMarkActions(removals: removals)
    }

    @ViewBuilder
    func offlineAction(removals: Bool) -> some View {
        if isKept == removals, isKept || actions.canKeepOffline {
            // A file kept through a pinned folder removes that folder, after a confirmation naming it.
            RemovableMenuButton(
                title: OfflineBulkAction(isKept: isKept).title,
                icon: MenuIcon.keepOffline.image,
                isRemoval: isKept
            ) {
                store.send(.offlineToggleButtonTapped(item))
            }
        }
    }

    /// Only folders can be favorited: the server 400s on anything else.
    @ViewBuilder
    func folderMarkActions(removals: Bool) -> some View {
        if item.isDirectory, !store.shouldShowDeviceContent, store.favoritePaths.contains(item.id) == removals {
            let favorite = FavoriteToggle(isFavorite: removals)
            RemovableMenuButton(
                title: favorite.title,
                icon: favorite.menuIcon,
                isRemoval: false
            ) {
                store.send(.favoriteToggleButtonTapped(item))
            }
            .disabled(!store.hasLoadedFavorites)
            LaunchFolderMenuButton(
                toggle: LaunchFolderToggle(isLaunchFolder: store.launchFolder == item.id),
                onToggle: { store.send(.launchFolderToggled(item)) }
            )
        }
    }

    private var isInListing: Bool {
        store.items[id: item.id] != nil
    }

    private var isGetInfoAvailable: Bool {
        #if os(macOS)
            !store.directoryPath.isEmpty || !isInListing
        #elseif os(iOS)
            true
        #endif
    }
}

@MainActor
private enum PreviewSample {
    static let folder = FileItem(
        name: SampleName.projects,
        path: "",
        dateModified: .distantPast,
        size: 0,
        kind: FileItem.directoryKind
    )

    /// A folder kept offline and in the favorites, so the last group shows both removals in red.
    static func menu() -> some View {
        var state = BrowseFeature.State(
            serverURL: URL(fileURLWithPath: "/"),
            directoryPath: "",
            title: "Files"
        )
        state.offline = BrowseOfflineFeature.State(cacheScope: state.cacheScope, directoryPath: "", pinned: [folder.id])
        state.favoritePaths = [folder.id]
        return Menu(SampleName.projects) {
            FileActionsMenu(store: Store(initialState: state) { BrowseFeature() }, item: folder, onShare: { _ in })
        }
        .padding()
        .background(Color.backgroundPrimary)
    }
}

#Preview("Folder kept offline and favorited") {
    PreviewSample.menu()
}

extension View {
    func regularMenuShortcut(_ key: KeyEquivalent, modifiers: EventModifiers = .command) -> some View {
        #if os(macOS)
            regularMenuShortcut(KeyboardShortcut(key, modifiers: modifiers))
        #elseif os(iOS)
            self
        #endif
    }
}
