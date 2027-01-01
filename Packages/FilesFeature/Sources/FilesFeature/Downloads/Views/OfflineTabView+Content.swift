import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSettings
import FilesSupport
import FilesTransfers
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
                download: download,
                zoom: zoom,
                isSortedByDate: store.sortOption == .dateAdded,
                isFirst: download.id == firstID,
                isLast: download.id == lastID,
                isSelecting: store.isSelecting,
                isSelected: store.selectedDownloadIDs.contains(download.id),
                onToggleSelection: { store.send(.itemSelectionToggled(download.id)) },
                onPreview: { store.send(.savedFile(.downloadPreviewButtonTapped(download))) },
                onDelete: { store.send(.savedFile(.deleteButtonTapped(download))) },
                onRename: { store.send(.savedFile(.renameButtonTapped(download))) }
            )
        }
    }

    var listContent: some View {
        DSGroupedList {
            if listPhase == .loading {
                if loadingStage == .due {
                    SkeletonFileRows(entries: OfflineTabSkeleton.entries)
                }
            } else {
                if isShowingPinned {
                    OfflinePinnedSection(
                        usages: displayedPinned,
                        phase: store.offlineRunPhase,
                        favorites: favorites,
                        serverURL: store.serverURL,
                        shouldShowThumbnails: store.preferences.shouldShowThumbnails,
                        isSelecting: store.isSelecting,
                        selectedPaths: store.selectedPinnedPaths,
                        zoom: zoom,
                        onOpen: pinnedTapped,
                        actions: pinnedActions
                    )
                }
                if isShowingPinned, !store.downloads.isEmpty {
                    Section { downloadRows } header: { DSFieldLabel(L10n.Offline.sectionSavedEarlier).listTitleEdge() }
                } else {
                    downloadRows
                }
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.top, .space4, for: .scrollContent)
        .scrollContentBackground(.hidden)
        .modifier(dragToSelect)
        .backgroundGradient(bottomEdge: .faded)
        .dismissKeyboardOnTap()
    }

    var gridContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: FileGridMetrics.sectionSpacing) {
                if listPhase == .loading {
                    if loadingStage == .due {
                        SkeletonGridSection(L10n.Grid.sectionFolders) {
                            FileGrid(.folders) {
                                SkeletonGridCells(entries: OfflineTabSkeleton.gridFolders)
                            }
                        }
                        SkeletonGridSection(L10n.Grid.sectionFiles) {
                            FileGrid {
                                SkeletonGridCells(entries: OfflineTabSkeleton.gridFiles)
                            }
                        }
                    }
                } else {
                    OfflinePinnedGrid(
                        folders: pinnedCells(isDirectory: true),
                        files: pinnedCells(isDirectory: false),
                        hasTrailing: !store.displayedDownloads.isEmpty
                    ) {
                        downloadCells
                    }
                }
            }
            .gridMargin()
            .animation(listPhase == .content ? DSMotion.listDiff : nil, value: store.displayedDownloads)
        }
        .modifier(dragToSelect)
        .backgroundGradient(bottomEdge: .faded)
        .dismissKeyboardOnTap()
    }

    func pinnedCells(isDirectory: Bool) -> OfflinePinnedGridCells {
        OfflinePinnedGridCells(
            usages: store.state.displayedPinned(from: offlineStore.usages, isDirectory: isDirectory),
            favorites: favorites,
            serverURL: store.serverURL,
            shouldShowThumbnails: store.preferences.shouldShowThumbnails,
            isSelecting: store.isSelecting,
            selectedPaths: store.selectedPinnedPaths,
            zoom: zoom,
            onOpen: pinnedTapped,
            actions: pinnedActions
        )
    }

    func pinnedLaunchFolder(_ root: OfflinePinnedRoot) -> LaunchFolderOption? {
        guard root.isDirectory else { return nil }
        return LaunchFolderOption(
            isLaunchFolder: store.launchFolder == root.path,
            onToggle: { store.send(.pinnedLaunchFolderToggleButtonTapped(root)) }
        )
    }

    var pinnedActions: OfflinePinnedActions {
        OfflinePinnedActions(
            onShare: BrowseFeature.State.canShareKeptFiles
                ? { store.send(.shareButtonTapped(pinnedPaths: [$0.path], saved: [])) }
                : nil,
            onInfo: { store.send(.info(.infoButtonTapped($0))) },
            onShowInFolder: { store.send(.enclosingFolderButtonTapped($0)) },
            onRename: { store.send(.pinnedRename(.renameButtonTapped($0))) },
            launchFolder: pinnedLaunchFolder,
            onRemove: { offlineStore.send(.removeButtonTapped(path: $0), animation: DSMotion.listDiff) }
        )
    }

    var dragToSelect: OfflineTabDragToSelect {
        OfflineTabDragToSelect(
            isSelecting: store.isSelecting,
            selectedPinnedPaths: store.selectedPinnedPaths,
            selectedDownloadIDs: store.selectedDownloadIDs,
            pinnedPaths: displayedPinned.map(\.root.path),
            displayedDownloadIDs: { store.displayedDownloads.map(\.id) },
            onSweep: { store.send(.selectionSwept(pinnedPaths: $0, downloadIDs: $1)) }
        )
    }

    var isShowingPinned: Bool {
        !displayedPinned.isEmpty
    }

    var downloadCells: some View {
        ForEach(store.displayedDownloads) { download in
            DownloadGridCell(
                download: download,
                zoom: zoom,
                isSelecting: store.isSelecting,
                isSelected: store.selectedDownloadIDs.contains(download.id),
                onToggleSelection: { store.send(.itemSelectionToggled(download.id)) },
                onPreview: { store.send(.savedFile(.downloadPreviewButtonTapped(download))) },
                onDelete: { store.send(.savedFile(.deleteButtonTapped(download))) },
                onRename: { store.send(.savedFile(.renameButtonTapped(download))) }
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
            failureDetails: store.failureDetails,
            onFailureDetailsTapped: { store.send(.failureDetailsButtonTapped) },
            onClearSearch: { store.send(.searchQueryChanged("")) },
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
            onPreview: { store.send(.savedFile(.downloadPreviewButtonTapped($0))) }
        )
        #if os(iOS)
        .previewZoom(zoom)
        #endif
    }
}
