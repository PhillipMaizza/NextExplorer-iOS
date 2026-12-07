import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Localization
import SwiftUI

enum OfflineTabSkeleton {
    static let entries = [
        (8, 4, 7), (13, 5, 4), (6, 3, 9), (11, 4, 5), (16, 5, 6),
        (7, 3, 8), (10, 4, 4), (5, 4, 10), (12, 5, 5), (9, 3, 7),
    ].map { name, size, location in
        SkeletonEntry(
            name: SkeletonEntry.text(name),
            subtitle: "\(SkeletonEntry.text(size)) • \(SkeletonEntry.text(location))"
        )
    }
}

#if os(macOS)
    typealias OfflineTable = MacOfflineTableView
#else
    typealias OfflineTable = OfflinePadTable
#endif

struct OfflineTabView: View {
    @Bindable var store: StoreOf<OfflineTabFeature>
    let offlineStore: StoreOf<OfflineManageFeature>
    /// Favorites, so a pinned favorite folder keeps its icon and color.
    var favorites: IdentifiedArrayOf<Favorite> = []
    /// The offline run's phase, kept here so the list updates per phase, not per progress tick.
    @State var offlinePhase = OfflineDownloadProgress.Phase.idle
    /// The same list or grid choice as Browse and Favorites, so a folder opened from this tab keeps it.
    @AppStorage(AppStorageKeys.browseViewMode) var viewModeRaw = FileListViewMode.list.rawValue

    @State var previewedDownload: LocalDownload?
    @State var isSortSheetPresented = false
    /// Native `.zoom` open + swipe to dismiss morph between a kept file or download and its preview.
    @Namespace var previewTransition
    @State var sourceVisibility = PreviewSourceVisibility()

    var zoom: PreviewZoomContext {
        PreviewZoomContext(namespace: previewTransition, visibility: sourceVisibility)
    }

    var viewMode: FileListViewMode {
        #if os(macOS)
            .list
        #else
            FileListViewMode(rawValue: viewModeRaw) ?? .list
        #endif
    }

    @Environment(\.isRegularLayout) var isRegularLayout

    var isTable: Bool {
        isRegularLayout && viewMode != .grid
    }

    var isPadTable: Bool {
        #if os(iOS)
            isRegularLayout
        #else
            false
        #endif
    }

    /// The pinned items to show: filtered by the search text and ordered like the downloads.
    var displayedPinned: [OfflinePinnedRootUsage] {
        OfflineTabFeature.displayedPinned(
            offlineStore.usages,
            searchQuery: store.searchQuery,
            sortOption: store.sortOption,
            sortDirection: store.sortDirection
        )
    }

    /// In select mode a pinned item is picked; otherwise a folder opens in place and a file in a preview.
    func pinnedTapped(_ root: OfflinePinnedRoot) {
        store.send(store.isSelecting ? .pinnedSelectionToggled(path: root.path) : .pinnedItemTapped(root))
    }

    /// The one screen state, derived from the store: skeleton until the first response lands
    /// (`store.phase`), then error, empty, no results, or the list. `phase.errorMessage` is
    /// non nil only on a first load failure with nothing to show, so it needs no empty guard.
    var listPhase: ListPhase {
        .derive(
            hasError: store.errorMessage != nil,
            hasLoaded: store.phase.hasLoaded,
            isEmpty: store.downloads.isEmpty && offlineStore.isEmpty,
            hasNoResults: !store.searchQuery.isEmpty && store.displayedDownloads.isEmpty && displayedPinned.isEmpty
        )
    }

    var body: some View {
        NavigationStack(path: $store.scope(state: \.path, action: \.path)) {
            Group {
                if isTable {
                    if listPhase == .loading {
                        #if os(macOS)
                            BrowseDelayedSkeleton { MacBrowseTableSkeleton() }
                        #else
                            DSSpinner()
                        #endif
                    } else {
                        table
                            .backgroundGradient()
                            .transition(.opacity)
                    }
                } else if viewMode == .list {
                    listContent
                } else {
                    gridContent
                }
            }
            // Full bleed *before* `.overlay` below: without a frame fixed to the screen size
            // up front, the List's own intrinsic size can lag a frame behind on first
            // appearance, and the overlay (centered by default on whatever frame it currently
            // sees) visibly slides from that transient small frame to the real one.
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay {
                if isTable {
                    stateOverlay
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                PinnedTitleSearchHeader(
                    title: L10n.Tab.offline,
                    selectionTitle: store.isSelecting ? L10n.Common.selectedCount(store.selectedCount) : nil,
                    subtitle: isTable && !listPhase.showsFootnote ? nil : L10n.Offline.footnote,
                    searchText: $store.searchQuery.sending(\.searchQueryChanged),
                    shouldShowSearchField: listPhase.showsSearchField,
                    shouldFadeIntoContent: !isTable,
                    inspector: store.inspectorToggle
                )
            }
            .modifier(OfflineInspectorPane(
                store: store,
                offlineStore: offlineStore,
                pinned: displayedPinned
            ) { previewedDownload = $0 })
            // No refresh control: the tab lists what is on the device, read again on appear and
            // whenever an offline run finishes; there is nothing on the server to sync.
            // Skeleton rows live inside the List/grid (see `listContent`/`gridContent`); the
            // empty/error message is an overlay fed the list's pull to refresh drag so it
            // rubber bands with it. One animation crossfades the whole state change.
            .overlay {
                if !isTable {
                    stateOverlay
                }
            }
            .animation(DSMotion.contentReveal, value: listPhase)
            .featureToast(error: store.actionErrorMessage)
            #if os(iOS)
                .modifier(PadOfflineChrome(
                    store: store,
                    offlineStore: offlineStore,
                    pinnedPaths: displayedPinned.map(\.root.path),
                    isGrid: .isGrid(
                        $viewModeRaw,
                        grid: FileListViewMode.grid.rawValue,
                        list: FileListViewMode.list.rawValue
                    )
                ))
                .toolbar {
                    if !isRegularLayout {
                        OfflineCompactToolbar(
                            store: store,
                            hasItems: !store.downloads.isEmpty || !offlineStore.isEmpty,
                            pinnedPaths: displayedPinned.map(\.root.path),
                            isGridView: viewMode == .grid,
                            onSort: { isSortSheetPresented = true },
                            onToggleViewMode: {
                                withAnimation(DSMotion.contentReveal) {
                                    viewModeRaw = viewMode.toggled.rawValue
                                }
                            }
                        )
                    }
                }
                .modifier(OfflineSortSheet(store: store, isPresented: $isSortSheetPresented))
            #endif
                .selectModeChrome(isSelecting: store.isSelecting)
                .prefersToolbarItemsInVerticalBar()
                .toolbar {
                    // The bar's actions only once something is picked, never greyed out over nothing.
                    if !isPadTable, store.isSelecting, store.selectedCount > 0 {
                        OfflineSelectionToolbar(
                            selectedPinnedPaths: displayedPinned.map(\.root.path)
                                .filter(store.selectedPinnedPaths.contains),
                            selectedDownloadURLs: store.selectedDownloadURLs,
                            onRemoveFromOffline: { offlineStore.send(.removeSelectionTapped(paths: $0)) },
                            onDelete: { store.send(.bulkDeleteTapped) }
                        )
                    }
                }
                .downloadDeleteAlerts(store: store)
                .offlineRemovalAlert(
                    offlineStore.removal,
                    onConfirm: {
                        offlineStore.send(.removeConfirmed, animation: DSMotion.listDiff)
                        if store.isSelecting {
                            store.send(.pinnedSelectionRemoved)
                        }
                    },
                    onCancel: { offlineStore.send(.removeCancelled) }
                )
                .downloadRenameSheet(store: store)
                .modifier(PreviewHostCover(
                    host: $store.scope(state: \.previewHost, action: \.previewHost),
                    zoom: zoom,
                    onViewShares: { store.send(.viewSharesFromPreviewTapped) }
                ))
                .fullScreenCover(item: $previewedDownload) { download in
                    ZoomingPreview(sourceID: download.id, context: zoom) {
                        FilePreviewContainerView(
                            fileURL: download.url,
                            errorMessage: nil,
                            onDismiss: { previewedDownload = nil },
                            onRename: {
                                previewedDownload = nil
                                store.send(.renameTapped(download))
                            },
                            onDelete: {
                                previewedDownload = nil
                                store.send(.deleteTapped(download))
                            }
                        )
                    }
                }
                .navigationBarTitleDisplayMode(.inline)
                .navigationHistoryTitle(L10n.Tab.offline)
                .task {
                    store.send(.onAppear)
                    offlineStore.send(.onAppear)
                }
                .onAppear { sourceVisibility.isScreenVisible = true }
                .onDisappear { sourceVisibility.isScreenVisible = false }
                // The account's folder can become known after the first listing (`me` answering, or the
                // recorded one read at an offline launch): list it again so its files show.
                .onChange(of: store.downloadScope) { _, scope in
                    if !scope.isEmpty {
                        store.send(.refreshButtonTapped)
                    }
                }
                .onChange(of: displayedPinned.map(\.root.path)) { _, paths in
                    if store.isSelecting {
                        store.send(.shownPinnedPathsChanged(paths))
                    }
                }
                .onOfflinePhaseChange(isInitial: true) { offlinePhase = $0 }
                // Only a run finishing while the tab is up reads it again; `.task` covers appearing.
                .onOfflinePhaseChange { phase in
                    if phase == .completed {
                        Task { @MainActor in offlineStore.send(.onAppear) }
                    }
                }
                .paneContentInset()
        } destination: { pushed in
            BrowseContentView(store: pushed)
        }
        .tint(Color.accent)
        #if os(iOS)
            .modifier(PadFolderInspector(screen: store.visibleFolder))
        #endif
            .instantPushOnMac(depth: store.path.count)
    }
}
