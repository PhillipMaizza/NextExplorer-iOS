import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Localization
import SwiftUI

extension OfflineTabView {
    @ViewBuilder
    var downloadRows: some View {
        let downloads = store.displayedDownloads
        let firstID = downloads.first?.id
        let lastID = downloads.last?.id
        ForEach(downloads) { download in
            DownloadListRow(
                store: store,
                download: download,
                zoom: zoom,
                isFirst: download.id == firstID,
                isLast: download.id == lastID,
                onPreview: { previewedDownload = download }
            )
        }
    }

    var listContent: some View {
        DSGroupedList {
            if listPhase == .loading {
                SkeletonFileRows(entries: OfflineTabSkeleton.entries)
            } else {
                if isShowingPinned {
                    OfflinePinnedSection(
                        store: offlineStore,
                        usages: displayedPinned,
                        phase: offlinePhase,
                        favorites: favorites,
                        serverURL: store.serverURL,
                        shouldShowThumbnails: store.preferences.shouldShowThumbnails,
                        isSelecting: store.isSelecting,
                        selectedPaths: store.selectedPinnedPaths,
                        zoom: zoom,
                        onOpen: pinnedTapped
                    )
                }
                if isShowingPinned, !store.downloads.isEmpty {
                    Section { downloadRows } header: { DSFieldLabel(L10n.Offline.sectionSavedEarlier) }
                } else {
                    downloadRows
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .modifier(OfflineTabDragToSelect(store: store, pinnedPaths: displayedPinned.map(\.root.path)))
        .backgroundGradient()
        .dismissKeyboardOnTap()
    }

    var gridContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: FileGridMetrics.sectionSpacing) {
                if listPhase == .loading {
                    FileGrid {
                        SkeletonGridCells(entries: OfflineTabSkeleton.entries)
                    }
                } else {
                    OfflinePinnedGrid(
                        cells: OfflinePinnedGridCells(
                            store: offlineStore,
                            usages: displayedPinned,
                            favorites: favorites,
                            serverURL: store.serverURL,
                            shouldShowThumbnails: store.preferences.shouldShowThumbnails,
                            isSelecting: store.isSelecting,
                            selectedPaths: store.selectedPinnedPaths,
                            zoom: zoom,
                            onOpen: pinnedTapped
                        )
                    ) {
                        downloadCells
                    }
                }
            }
            .padding(FileGridMetrics.margin)
            .animation(listPhase == .content ? DSMotion.listDiff : nil, value: store.displayedDownloads)
        }
        .modifier(OfflineTabDragToSelect(store: store, pinnedPaths: displayedPinned.map(\.root.path)))
        .backgroundGradient()
        .dismissKeyboardOnTap()
    }

    var isShowingPinned: Bool {
        !displayedPinned.isEmpty
    }

    var downloadCells: some View {
        ForEach(store.displayedDownloads) { download in
            DownloadGridCell(
                store: store,
                download: download,
                zoom: zoom,
                onPreview: { previewedDownload = download }
            )
        }
    }

    var stateOverlay: some View {
        ListStateOverlay(
            phase: listPhase,
            loadPhase: store.phase,
            emptyIcon: IconKit.availableOffline,
            emptyMessage: L10n.Offline.tabEmpty,
            noResultsMessage: L10n.EmptyState.noSearchMatches(store.searchQuery),
            guide: .offline,
            onRetry: { store.send(.refreshButtonTapped) }
        )
        .environment(\.showOffline, nil)
    }

    var table: some View {
        OfflineTable(
            store: store,
            offlineStore: offlineStore,
            pinned: displayedPinned,
            saved: store.displayedDownloads,
            favorites: favorites,
            onPreview: { previewedDownload = $0 }
        )
        #if os(iOS)
        .previewZoom(zoom)
        #endif
    }
}
