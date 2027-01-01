import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Localization
import SwiftUI

private enum Constants {
    static let listHeaderInset: CGFloat = .space16
}

/// The Offline tab's block of pinned items: one row per pinned file or folder with its size and a
/// swipe to remove. Live progress is the toolbar ring.
public struct OfflinePinnedSection: View {
    /// What to list, already filtered and ordered by the tab.
    let usages: [OfflinePinnedRootUsage]
    /// The offline run's phase, which every pinned row's state follows.
    var phase = OfflineDownloadProgress.Phase.idle
    var favorites: IdentifiedArrayOf<Favorite> = []
    var serverURL: URL?
    var shouldShowThumbnails = false
    var isSelecting = false
    var selectedPaths: Set<String> = []
    /// The tab's preview zoom, so a kept file grows from its row when opened.
    var zoom: PreviewZoomContext?
    var onOpen: (OfflinePinnedRoot) -> Void = { _ in }
    var onRename: ((OfflinePinnedRoot) -> Void)?
    var launchFolder: (OfflinePinnedRoot) -> LaunchFolderOption? = { _ in nil }
    var onRemove: (String) -> Void = { _ in }

    public init(
        usages: [OfflinePinnedRootUsage],
        phase: OfflineDownloadProgress.Phase = .idle,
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
        self.phase = phase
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
        Section {
            ForEach(Array(usages.enumerated()), id: \.element.id) { index, usage in
                OfflineManageRow(
                    usage: usage,
                    isFirst: index == 0,
                    isLast: index == usages.count - 1,
                    onOpen: { onOpen(usage.root) },
                    favorite: favorites.first { $0.path == usage.root.path },
                    syncState: OfflineSyncState(phase: phase),
                    serverURL: serverURL,
                    shouldShowThumbnails: shouldShowThumbnails,
                    isSelecting: isSelecting,
                    isSelected: selectedPaths.contains(usage.root.path),
                    matchedSource: usage.root.isDirectory ? nil : zoom?.source(for: usage.root.path),
                    onRename: onRename.map { rename in { rename(usage.root) } },
                    launchFolder: launchFolder(usage.root)
                ) {
                    onRemove(usage.root.path)
                }
            }
        } header: {
            if phase == .waitingForNetwork {
                DSNote(L10n.Offline.waitingForNetwork, kind: .info)
                    .textCase(nil)
                    .padding(.horizontal, -Constants.listHeaderInset)
            }
        }
    }
}

private let previewUsages = OfflinePreviewData.pinned

#Preview("Pinned") {
    List {
        OfflinePinnedSection(
            usages: previewUsages
        )
    }
}
