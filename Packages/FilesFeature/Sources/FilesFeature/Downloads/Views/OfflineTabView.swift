import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSettings
import FilesSupport
import Localization
import NXTSwiftUI
import SwiftUI

enum OfflineTabSkeleton {
    static let entries = [
        (8, 4, 7), (13, 5, 4), (6, 3, 9), (11, 4, 5), (16, 5, 6),
        (7, 3, 8), (10, 4, 4), (5, 4, 10), (12, 5, 5), (9, 3, 7),
    ].map { name, size, location in
        SkeletonEntry(
            name: SkeletonEntry.text(name),
            subtitle: "\(SkeletonEntry.text(size))\(InspectorMetrics.separator)\(SkeletonEntry.text(location))"
        )
    }

    static let gridFolders = [9, 6].map { name in
        SkeletonEntry(name: SkeletonEntry.text(name), isDirectory: true, subtitle: SkeletonEntry.text(4))
    }

    static let gridFiles = [8, 6, 9, 5, 7, 8, 6, 9, 7].map { name in
        SkeletonEntry(name: SkeletonEntry.text(name), subtitle: SkeletonEntry.text(4))
    }
}

#if os(macOS)
    typealias OfflineTable = MacOfflineTableView
#else
    typealias OfflineTable = OfflinePadTable
#endif

struct OfflineTabView: FileListModeView {
    @Bindable var store: StoreOf<OfflineTabFeature>
    let offlineStore: StoreOf<OfflineManageFeature>
    /// Favorites, so a pinned favorite folder keeps its icon and color.
    var favorites: IdentifiedArrayOf<Favorite> = []
    /// The same list or grid choice as Browse and Favorites, so a folder opened from this tab keeps it.
    @AppStorage(AppStorageKeys.browseViewMode) var viewModeRaw = FileListViewMode.list.rawValue

    @Namespace var previewTransition
    @State var sourceVisibility = PreviewSourceVisibility()
    @State var loadingStage = LoadingStage.initial
    @Environment(\.isRegularLayout) var isRegularLayout

    /// The pinned items to show: filtered by the search text and ordered like the downloads.
    var displayedPinned: [OfflinePinnedRootUsage] {
        store.state.displayedPinned(from: offlineStore.usages)
    }

    func pinnedTapped(_ root: OfflinePinnedRoot) {
        store.send(store.isSelecting ? .pinnedSelectionToggled(path: root.path) : .pinnedItemButtonTapped(root))
    }

    /// The one screen state, derived from the store: skeleton until the first response lands
    /// (`store.phase`), then error, empty, no results, or the list. `phase.errorMessage` is
    /// non nil only on a first load failure with nothing to show, so it needs no empty guard.
    var listPhase: ListPhase {
        .derive(
            hasError: store.errorMessage != nil,
            hasLoaded: store.phase.hasLoaded && offlineStore.phase.hasLoaded,
            isEmpty: store.downloads.isEmpty && offlineStore.isEmpty,
            hasNoResults: !store.searchQuery.isEmpty && store.displayedDownloads.isEmpty && displayedPinned.isEmpty
        )
    }

    private var inspectorPane: OfflineInspectorPane {
        OfflineInspectorPane(store: store, offlineStore: offlineStore, pinned: displayedPinned) {
            store.send(.savedFile(.downloadPreviewButtonTapped($0)))
        }
    }

    private var headerSubtitle: String? {
        if isTable, !listPhase.showsChrome {
            nil
        } else if isTable, store.isSelecting {
            SelectionTitle.subtitle(count: store.selectedCount, of: store.displayedDownloads.count)
        } else {
            L10n.Offline.footnote
        }
    }

    var body: some View {
        NavigationStack(path: $store.scope(state: \.stack.path, action: \.stack.path)) {
            Group {
                FileListModeContent(
                    isTable: isTable,
                    isLoading: listPhase == .loading,
                    viewMode: viewMode,
                    table: { table },
                    skeleton: { ColumnsTableSkeleton(columns: SkeletonColumn.offline) },
                    list: { listContent },
                    grid: { gridContent }
                )
            }
            // Full bleed *before* `.overlay` below: without a frame fixed to the screen size
            // up front, the List's own intrinsic size can lag a frame behind on first
            // appearance, and the overlay (centered by default on whatever frame it currently
            // sees) visibly slides from that transient small frame to the real one.
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay {
                if isTable || !isRegularLayout {
                    stateOverlay
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                PinnedTitleSearchHeader(
                    title: L10n.Tab.offline,
                    selectionTitle: store.isSelecting ? SelectionTitle.text(count: store.selectedCount) : nil,
                    subtitle: headerSubtitle,
                    searchText: $store.searchQuery.sending(\.searchQueryChanged),
                    shouldShowSearchField: loadingStage.showsSearch(
                        listPhase.showsSearch,
                        isLoading: listPhase == .loading
                    ),
                    shouldFadeIntoContent: !isTable,
                    inspector: store.inspectorToggle
                ) {
                    if isRegularLayout, let refreshFailure = store.refreshFailure {
                        let parts = ErrorMessageParts(refreshFailure)
                        FailureBanner(title: parts.title, detail: parts.advice, inset: PaneInset.sectionHeader) {
                            store.send(.refreshButtonTapped)
                        }
                    }
                }
                .animation(nil, value: listPhase)
            }
            #if os(macOS)
            .modifier(inspectorPane)
            #endif
            // No refresh control: the tab lists what is on the device, read again on appear and
            // whenever an offline run finishes; there is nothing on the server to sync.
            // Skeleton rows live inside the List/grid (see `listContent`/`gridContent`); the
            // empty/error message is an overlay fed the list's pull to refresh drag so it
            // rubber bands with it. One animation crossfades the whole state change.
            .overlay {
                if !isTable, isRegularLayout {
                    stateOverlay
                }
            }
            .animation(DSMotion.contentReveal, value: listPhase)
            .trackingLoading($loadingStage, isLoading: listPhase == .loading, showsSearch: listPhase.showsSearch)
            .featureToast(error: store.actionErrorMessage)
            .featureToast(error: isRegularLayout ? nil : store.refreshFailure)
            #if os(iOS)
                .modifier(PadOfflineChrome(
                    store: store,
                    offlineStore: offlineStore,
                    pinned: displayedPinned,
                    isGrid: viewModeRaw == FileListViewMode.grid.rawValue
                ))
                .transferRingToolbar()
                .toolbar {
                    if !isRegularLayout {
                        OfflineCompactToolbar(
                            store: store,
                            hasItems: !store.downloads.isEmpty || !offlineStore.isEmpty,
                            pinnedPaths: displayedPinned.map(\.root.path),
                            isGridView: viewMode == .grid,
                            onSort: { store.send(.sortSheetButtonTapped) },
                            onToggleViewMode: {
                                withAnimation(DSMotion.contentReveal) {
                                    viewModeRaw = viewMode.toggled.rawValue
                                }
                            }
                        )
                    }
                }
                .modifier(OfflineSortSheet(store: store, isPresented: $store.isSortSheetPresented))
                .selectionPanel(selectionPanelActions)
            #endif
                .selectModeChrome(isSelecting: store.isSelecting)
                .prefersToolbarItemsInVerticalBar()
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
                .downloadSavedFileSheets(store: store, zoom: zoom)
            #if os(iOS)
                .keptFilesShareSheet(store.keptShare) { store.send(.shareDismissed) }
            #endif
                .navigationBarTitleDisplayMode(.inline)
                .navigationHistoryTitle(L10n.Tab.offline)
                .onAppear {
                    sourceVisibility.isScreenVisible = true
                    store.send(.onAppear)
                    offlineStore.send(.onAppear)
                }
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
                .onOfflinePhaseChange(isInitial: true) { store.send(.offlineRunPhaseChanged($0)) }
                // Only a run finishing while the tab is up reads it again; `.task` covers appearing.
                .onOfflinePhaseChange { offlineStore.send(.offlineRunPhaseChanged($0)) }
                .paneContentInset()
        } destination: { pushed in
            BrowseContentView(store: pushed)
        }
        .tint(Color.accent)
        #if os(iOS)
            .modifier(inspectorPane)
            .modifier(PadFolderInspector(screen: store.visibleFolder))
        #endif
            .instantPushOnMac(depth: store.stack.path.count)
    }
}
