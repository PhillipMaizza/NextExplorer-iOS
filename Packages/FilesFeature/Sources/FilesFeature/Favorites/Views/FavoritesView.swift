import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSettings
import FilesSupport
import Localization
import NXTSwiftUI
import SwiftUI

#if os(macOS)
    typealias FavoritesTable = MacFavoritesTableView
#else
    typealias FavoritesTable = FavoritesPadTable
#endif

struct FavoritesView: FileListModeView {
    @Bindable var store: StoreOf<FavoritesFeature>
    /// One list or grid choice for Browse, Favorites and Offline, so switching it in one is switching it everywhere.
    @AppStorage(AppStorageKeys.browseViewMode) var viewModeRaw = FileListViewMode.list.rawValue

    /// How far the list is pulled below rest, fed to the empty/error overlay so it follows the
    /// pull to refresh rubber band instead of staying pinned.
    @State var pullOffset: CGFloat = 0
    @Namespace var previewTransition
    @State var sourceVisibility = PreviewSourceVisibility()
    @Environment(\.isRegularLayout) var isRegularLayout

    /// The one screen state, derived from the store: skeleton until the first response lands
    /// (`store.phase`), then error / empty / no results / the list. `phase.errorMessage` is
    /// non nil only on a first load failure with nothing to show, so it needs no empty guard.
    var listPhase: ListPhase {
        // The favorites list's own error / loading / empty precedence comes first (same shape as
        // every tab). Only once that resolves to `.content` while a query is active does the
        // screen follow the recursive search submachine instead: it shows file results across the
        // favorited folders, keyed off `searchPhase`/results rather than the favorites list.
        let base = ListPhase.derive(
            hasError: store.errorMessage != nil,
            hasLoaded: store.phase.hasLoaded,
            isEmpty: store.favorites.isEmpty,
            hasNoResults: store.hasNoMatchingFavorites
        )
        guard base == .content, store.isSearching else { return base }
        if store.search.searchPhase.errorMessage != nil, store.search.fileSearchResults == nil {
            return .error
        }
        if !store.search.searchPhase.hasLoaded, store.search.fileSearchResults == nil {
            return .loading
        }
        return store.displayedSearchResults.isEmpty ? .noResults : .content
    }

    var overlayLoadPhase: DataPhase {
        store.isSearching ? store.search.searchPhase : store.phase
    }

    var bulkRemoveConfirmationTitle: String {
        L10n.Favorites.removeConfirm(store.selectedFavoriteIDs.count)
    }

    var stateOverlay: some View {
        ListStateOverlay(
            phase: listPhase,
            loadPhase: overlayLoadPhase,
            emptyIcon: IconKit.star,
            emptyMessage: L10n.Favorites.emptyList,
            noResultsMessage: store.noResultsMessage,
            pullOffset: pullOffset,
            guide: .favorites,
            failureDetails: store.failureDetails,
            onFailureDetailsTapped: { store.send(.failureDetailsButtonTapped) },
            onRetry: { store.send(store.isSearching ? .search(.searchRetryButtonTapped) : .refreshButtonTapped) }
        )
    }

    /// The folder path bar is `SplitDetailBreadcrumb`, floating over the split view: an iPhone
    /// shows none.
    var body: some View {
        NavigationStack(path: $store.scope(state: \.stack.path, action: \.stack.path)) {
            rootContent
            #if os(macOS)
                .modifier(FavoritesInspector(store: store))
            #endif
                .paneContentInset()
        } destination: { store in
            BrowseContentView(store: store)
                .hidesSystemBackOnMac()
        }
        .platformAccentTint()
        #if os(iOS)
            .modifier(FavoritesInspector(store: store))
            .modifier(PadFolderInspector(screen: store.visibleFolder))
        #endif
            .instantPushOnMac(depth: store.stack.path.count)
    }

    var rootContent: some View {
        Group {
            if store.isSearching {
                FavoritesSearchResultsList(store: store, phase: listPhase, pullOffset: $pullOffset, zoom: zoom)
            } else {
                FileListModeContent(
                    isTable: isTable,
                    isLoading: listPhase == .loading,
                    viewMode: viewMode,
                    table: { table },
                    skeleton: { ColumnsTableSkeleton(
                        columns: SkeletonColumn.favorites,
                        items: SkeletonColumn.folderItems
                    ) },
                    list: { listContent },
                    grid: { gridContent }
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay {
            if isTable || !isRegularLayout {
                stateOverlay
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            PinnedTitleSearchHeader(
                title: L10n.Favorites.navigationTitle,
                selectionTitle: store.isSelecting ? L10n.Common.selectedCount(store.selectedFavoriteIDs.count) : nil,
                subtitle: store.displayedFavorites.isEmpty
                    ? nil
                    : L10n.Shared
                        .itemCount(store.displayedFavorites.count),
                searchText: $store.search.searchQuery.sending(\.search.searchQueryChanged),
                shouldShowSearchField: !store.favorites.isEmpty || !store.search.searchQuery.isEmpty,
                shouldFadeIntoContent: !isTable,
                isSearchPending: store.isSearchPending,
                inspector: store.inspectorToggle
            ) {
                if isRegularLayout, !store.isSearching, case let .cached(fetchedAt) = store.dataSource {
                    SavedCopyBanner(fetchedAt: fetchedAt) { store.send(.refreshButtonTapped) }
                        .transition(.opacity)
                }
                #if os(iOS)
                    if store.isSearching, !store.availableSearchCategories.isEmpty {
                        SearchFilterChips(
                            availableCategories: store.availableSearchCategories,
                            selectedCategories: store.search.selectedSearchCategories,
                            onToggle: { store.send(.search(.searchCategoryToggled($0)), animation: DSMotion.listDiff) },
                            onSelectAll: { store.send(.search(.searchFilterCleared), animation: DSMotion.listDiff) }
                        )
                        .padding(.bottom, isRegularLayout ? .space12 : .zero)
                    }
                #endif
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                if store.isSearchTermTooShort, !store.hasNoMatchingFavorites {
                    SearchStatusFooter(message: SearchStatusFooter.tooShortMessage, canShowMore: false, onShowMore: {})
                        .background(Color.backgroundPrimary, ignoresSafeAreaEdges: .bottom)
                        .transition(.opacity)
                }
                if !isRegularLayout, case let .cached(fetchedAt) = store.dataSource {
                    DSNote(L10n.Browse.offlineBannerDetail(OfflineRelativeTime.string(from: fetchedAt)), kind: .warning)
                        .padding(.horizontal, .space16)
                        .padding(.vertical, .space8)
                        .background(Color.backgroundPrimary, ignoresSafeAreaEdges: .bottom)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .animation(DSMotion.stateFade, value: store.dataSource)
        .animation(DSMotion.stateFade, value: store.isSearchTermTooShort)
        .syncRefreshFeedback(errorMessage: store.errorMessage) {
            await store.send(.refreshButtonTapped).finish()
        }
        // Skeleton rows live inside the List/grid (see `listContent`/`gridContent`); the
        // empty/error message is an overlay fed the list's pull to refresh drag so it
        // rubber bands with it. One animation cross fades the whole state change.
        .overlay {
            if !isTable, isRegularLayout {
                stateOverlay
            }
        }
        .animation(DSMotion.contentReveal, value: listPhase)
        .featureToast(error: store.actionErrorMessage)
        .prefersToolbarItemsInVerticalBar()
        .transferRingToolbar()
        #if os(iOS)
            .toolbar {
                if !isPadTable {
                    selectSortToolbar(
                        SelectSortState(
                            isSelecting: store.isSelecting,
                            isAllSelected: store.isAllSelected,
                            menuItems: store.favorites.isEmpty ? [] : [.select, .viewMode],
                            isGridView: viewMode == .grid
                        ),
                        actions: SelectSortActions(
                            toggleSelectMode: { store.send(.selectModeToggled) },
                            toggleSelectAll: { store.send(
                                store.isAllSelected
                                    ? .deselectAllButtonTapped
                                    : .selectAllButtonTapped
                            )
                            },
                            toggleViewMode: {
                                withAnimation(DSMotion.contentReveal) {
                                    viewModeRaw = viewMode.toggled.rawValue
                                }
                            }
                        ),
                        sortMenu: { EmptyView() }
                    )
                }
            }
        #endif
            // Below the toolbar, so its Cancel can hide the circles before select mode ends.
            .selectModeChrome(isSelecting: store.isSelecting)
            .dsSheet(item: $store.scope(state: \.editSheet, action: \.editSheet)) { editStore in
                FavoriteEditSheet(store: editStore, onClose: { store.send(.editSheet(.dismiss)) })
            }
            .modifier(PreviewHostCover(
                host: $store.scope(state: \.previewCover.host, action: \.previewCover.host),
                zoom: zoom,
                onViewShares: { store.send(.previewCover(.viewSharesButtonTapped)) }
            ))
            .toolbar {
                // The bar's actions only once something is picked, never greyed out over nothing. Showing
                // the saved list with no network, only taking kept folders off the device works, so with
                // nothing kept picked there is no bar at all.
                let isOffline = store.dataSource != .live
                let action = store.selectedOfflineAction
                if !isPadTable, store.isSelecting, !store.selectedFavoriteIDs.isEmpty, store.canActOnSelection {
                    #if os(iOS)
                        ToolbarItem(placement: .bottomBar) {
                            Spacer()
                        }
                    #endif
                    ToolbarItem(placement: .selectionBar) {
                        SelectionToolbarButton(
                            icon: action?.icon ?? IconKit.availableOffline,
                            accessibilityLabel: action?.title ?? L10n.Browse.actionAvailableOffline,
                            isDisabled: action == nil
                        ) {
                            store.send(.bulkOfflineButtonTapped)
                        }
                    }
                    if !isOffline {
                        ToolbarItem(placement: .selectionBar) {
                            // A struck star, not trash: the underlying folders and files stay, so "delete"
                            // iconography would overstate what the action does.
                            SelectionToolbarButton(
                                icon: IconKit.unfavorite,
                                role: .destructive,
                                tint: .red,
                                accessibilityLabel: L10n.Favorites.actionRemoveFromFavorites,
                                isDisabled: store.selectedFavoriteIDs.isEmpty
                            ) {
                                store.send(.bulkRemoveButtonTapped)
                            }
                        }
                    }
                }
            }
            // Dismiss disabled: the sheet only closes through its own buttons, which drive the reducer.
            .dsAlert(isPresented: .constant(store.bulkRemovePhase.isConfirming)) {
                DSAlertSheet(
                    icon: .unfavorite,
                    title: bulkRemoveConfirmationTitle,
                    message: L10n.Favorites.removeMessage,
                    confirmTitle: L10n.Common.remove,
                    role: .destructive,
                    onConfirm: { store.send(.bulkRemoveConfirmed) },
                    onDismiss: { store.send(.bulkRemoveCancelled) }
                )
            }
            .offlineRemovalAlert(
                store.offlineRemoval,
                onConfirm: { store.send(.offlineRemovalConfirmed, animation: DSMotion.listDiff) },
                onCancel: { store.send(.offlineRemovalCancelled) }
            )
            .navigationHistoryTitle(L10n.Favorites.navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
        #if os(iOS)
            .modifier(store.padChrome(isGrid: viewModeRaw == FileListViewMode.grid.rawValue))
        #endif
            .task {
                store.send(.onAppear)
            }
            .onAppear { sourceVisibility.isScreenVisible = true }
            .onDisappear { sourceVisibility.isScreenVisible = false }
            .onOfflinePhaseChange { store.send(.offlineRunPhaseChanged($0)) }
    }
}

#Preview {
    FavoritesView(
        store: FavoritePreviewData.store { $0.filesClient = .previewValue }
    )
}

#Preview("Empty") {
    FavoritesView(
        store: FavoritePreviewData.store { $0.filesClient.favorites = { _ in [] } }
    )
}
