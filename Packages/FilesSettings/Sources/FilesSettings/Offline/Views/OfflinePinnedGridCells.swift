import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Localization
import SwiftUI

/// The Offline tab's pinned items as grid tiles: a folder opens in place, a file in a preview from its
/// kept copy, and the context menu removes the pin (after the usual confirmation).
public struct OfflinePinnedGridCells: View {
    var usages: [OfflinePinnedRootUsage]
    var favorites: IdentifiedArrayOf<Favorite> = []
    var serverURL: URL?
    var shouldShowThumbnails = false
    var isSelecting = false
    var selectedPaths: Set<String> = []
    /// The tab's preview zoom, so a kept file grows from its tile when opened.
    var zoom: PreviewZoomContext?
    var onOpen: (OfflinePinnedRoot) -> Void = { _ in }
    var onRename: ((OfflinePinnedRoot) -> Void)?
    var launchFolder: (OfflinePinnedRoot) -> LaunchFolderOption? = { _ in nil }
    var onRemove: (String) -> Void = { _ in }

    public init(
        usages: [OfflinePinnedRootUsage],
        favorites: IdentifiedArrayOf<Favorite> = [],
        serverURL: URL? = nil,
        shouldShowThumbnails: Bool = false,
        isSelecting: Bool = false,
        selectedPaths: Set<String> = [],
        zoom: PreviewZoomContext? = nil,
        onOpen: @escaping (OfflinePinnedRoot) -> Void = { _ in },
        onRename: ((OfflinePinnedRoot) -> Void)? = nil,
        launchFolder: @escaping (OfflinePinnedRoot) -> LaunchFolderOption? = { _ in nil },
        onRemove: @escaping (String) -> Void = { _ in }
    ) {
        self.usages = usages
        self.favorites = favorites
        self.serverURL = serverURL
        self.shouldShowThumbnails = shouldShowThumbnails
        self.isSelecting = isSelecting
        self.selectedPaths = selectedPaths
        self.zoom = zoom
        self.onOpen = onOpen
        self.onRename = onRename
        self.launchFolder = launchFolder
        self.onRemove = onRemove
    }

    public var body: some View {
        ForEach(usages) { usage in
            let favorite = favorites.first { $0.path == usage.root.path }
            SelectableGridCell(
                selectionID: OfflineTabSweepID.pinned(usage.root.path),
                isSelecting: isSelecting,
                isSelected: selectedPaths.contains(usage.root.path),
                onTap: { onOpen(usage.root) }
            ) {
                GridCellView(
                    name: usage.displayName,
                    isDirectory: usage.root.isDirectory,
                    kind: usage.kind,
                    size: usage.sizeBytes,
                    thumbnailFile: usage.thumbnailFile,
                    serverURL: serverURL,
                    shouldShowThumbnails: shouldShowThumbnails,
                    customIcon: usage.root.isDirectory ? favorite.map { FavoriteIcon.symbol(for: $0.icon) } : nil,
                    customIconTint: favorite.flatMap { FavoriteColor.resolve($0.color) },
                    isCustomIconFilled: favorite.map { FavoriteIcon.isFilled($0.icon) } ?? false,
                    matchedSource: usage.root.isDirectory ? nil : zoom?.source(for: usage.root.path),
                    isAvailableOffline: true
                )
            } contextMenu: {
                if !isSelecting {
                    if let onRename {
                        RemovableMenuButton(title: L10n.Browse.actionRename, icon: IconKit.rename, isRemoval: false) {
                            onRename(usage.root)
                        }
                    }
                    if let launchFolder = launchFolder(usage.root) {
                        RemovableMenuButton(
                            title: LaunchFolderToggle(isLaunchFolder: launchFolder.isLaunchFolder).title,
                            icon: LaunchFolderToggle(isLaunchFolder: launchFolder.isLaunchFolder).icon,
                            isRemoval: false,
                            action: launchFolder.onToggle
                        )
                    }
                    RemovableMenuButton(title: L10n.Common.remove, icon: IconKit.delete, isRemoval: true) {
                        onRemove(usage.root.path)
                    }
                }
            }
        }
    }
}

/// The Offline tab's grid: pinned folders as cards first, then pinned files followed by `trailing`
/// (the tab's downloads), each in its own `FileGrid` so folders and files take their own columns.
public struct OfflinePinnedGrid<Trailing: View>: View {
    let folders: OfflinePinnedGridCells
    let files: OfflinePinnedGridCells
    @ViewBuilder let trailing: () -> Trailing

    public init(
        folders: OfflinePinnedGridCells,
        files: OfflinePinnedGridCells,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.folders = folders
        self.files = files
        self.trailing = trailing
    }

    public var body: some View {
        if !folders.usages.isEmpty {
            FileGrid(.folders) {
                folders
            }
        }
        FileGrid {
            files
            trailing()
        }
    }
}

#Preview("Pinned folders and files") {
    ScrollView {
        VStack(spacing: .space24) {
            OfflinePinnedGrid(
                folders: OfflinePinnedGridCells(usages: [
                    OfflinePinnedRootUsage(
                        root: OfflinePinnedRoot(path: SampleName.documents, isDirectory: true),
                        sizeBytes: 45_000_000
                    ),
                ]),
                files: OfflinePinnedGridCells(usages: [
                    OfflinePinnedRootUsage(
                        root: OfflinePinnedRoot(path: SampleName.notesText, isDirectory: false),
                        sizeBytes: 1_200
                    ),
                ])
            ) {
                EmptyView()
            }
        }
        .padding(FileGridMetrics.margin)
    }
}
