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
    var actions = OfflinePinnedActions()

    public init(
        usages: [OfflinePinnedRootUsage],
        favorites: IdentifiedArrayOf<Favorite> = [],
        serverURL: URL? = nil,
        shouldShowThumbnails: Bool = false,
        isSelecting: Bool = false,
        selectedPaths: Set<String> = [],
        zoom: PreviewZoomContext? = nil,
        onOpen: @escaping (OfflinePinnedRoot) -> Void = { _ in },
        actions: OfflinePinnedActions = OfflinePinnedActions()
    ) {
        self.usages = usages
        self.favorites = favorites
        self.serverURL = serverURL
        self.shouldShowThumbnails = shouldShowThumbnails
        self.isSelecting = isSelecting
        self.selectedPaths = selectedPaths
        self.zoom = zoom
        self.onOpen = onOpen
        self.actions = actions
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
                    customIcon: usage.root.isDirectory ? favorite.map { FavoriteIcon.rowSymbol(for: $0.icon) } : nil,
                    customIconTint: favorite.flatMap { FavoriteColor.resolve($0.color) },
                    isCustomIconFilled: favorite.map { FavoriteIcon.isFilled($0.icon) } ?? false,
                    matchedSource: usage.root.isDirectory ? nil : zoom?.source(for: usage.root.path),
                    subtitle: usage.sizeBytes == nil ? L10n.Common.loading : nil
                )
            } contextMenu: {
                if !isSelecting {
                    OfflinePinnedMenu(root: usage.root, actions: actions)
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
    private let hasFiles: Bool
    @ViewBuilder let trailing: () -> Trailing

    public init(
        folders: OfflinePinnedGridCells,
        files: OfflinePinnedGridCells,
        hasTrailing: Bool = false,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.folders = folders
        self.files = files
        hasFiles = hasTrailing || !files.usages.isEmpty
        self.trailing = trailing
    }

    public var body: some View {
        if !folders.usages.isEmpty {
            section(L10n.Grid.sectionFolders) {
                FileGrid(.folders) {
                    folders
                }
            }
        }
        if hasFiles {
            section(L10n.Grid.sectionFiles) {
                FileGrid {
                    files
                    trailing()
                }
            }
        }
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: FileGridMetrics.headerSpacing) {
            DSFieldLabel(title)
                .accessibilityAddTraits(.isHeader)
            content()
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
