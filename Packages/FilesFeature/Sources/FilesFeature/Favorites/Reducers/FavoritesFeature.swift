import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Localization

@Reducer
public struct FavoritesFeature {
    @ObservableState
    public struct State: Equatable {
        public var serverURL: URL
        @Shared(.inMemory(UserPreferences.sharedKey)) var preferences = UserPreferences()
        let cacheScope: String
        public var favorites: IdentifiedArrayOf<Favorite> = []
        /// The load lifecycle: `.idle` → `.loading` → `.loaded` / `.failed`. Drives the
        /// skeleton (`.loading` with no data) and the full screen error (`.failed`).
        public var phase: DataPhase = .idle
        /// A failed remove/reorder, or a refresh failure over an already populated list,
        /// surfaced as a toast rather than the full screen `phase.errorMessage`.
        public var actionErrorMessage: String?

        public var errorMessage: String? {
            phase.errorMessage
        }

        public var dataSource: CachedListSource = .live
        /// Ids of favorites whose folder is available offline, i.e. it is a pinned root or sits
        /// under one (so a downloaded subfolder favorite is flagged too). Drives the download
        /// badge on the row, mirroring `BrowseFeature.offlineItemIDs`.
        public var offlineFavoriteIDs: Set<Favorite.ID> = []
        /// The favorites whose folder is itself pinned, the only ones the toggle can unpin.
        public var offlinePinnedFavoriteIDs: Set<Favorite.ID> = []
        var offlineRemoval: OfflineRemovalRequest?

        var selectedOfflineAction: OfflineBulkAction? {
            OfflineBulkAction.resolve(
                selectedIDs: favorites.filter { selectedFavoriteIDs.contains($0.id) }.map(\.id),
                offlineIDs: offlineFavoriteIDs
            )
        }

        var isAllSelected: Bool {
            !displayedFavorites.isEmpty && selectedFavoriteIDs.count == displayedFavorites.count
        }

        var canActOnSelection: Bool {
            dataSource == .live || selectedOfflineAction == .remove
        }

        public var searchQuery = ""
        /// Recursive file search across every favorited folder's subtree, run while `searchQuery`
        /// is non-empty. `nil` until the first search of a session; the fan out merges one backend
        /// search per favorite. Distinct from `displayedFavorites`, which only ever name filters the
        /// favorite folders themselves.
        public var fileSearchResults: IdentifiedArrayOf<SearchResultItem>?
        public var searchOnDeviceIDs: Set<String> = []
        /// Lifecycle of the file search above: `.loading` on first run with no prior results,
        /// `.loaded` once merged results land, `.failed` when every favorite's search errored.
        public var searchPhase: DataPhase = .idle
        public var selectedSearchCategories: Set<FileCategory> = []
        @Presents public var editSheet: FavoriteEditFeature.State?
        /// A `BrowseFeature` scoped to a search hit's parent folder, presented as a full screen
        /// preview cover over the results: so tapping a file result opens it directly (no visible
        /// folder navigation) and dismissing returns straight to the results. Reuses Browse's whole
        /// preview subsystem rather than duplicating it.
        @Presents public var previewHost: BrowseFeature.State?
        public var isSelecting = false
        public var selectedFavoriteIDs: Set<Favorite.ID> = []
        public var bulkRemovePhase: ConfirmPhase = .idle
        public var removingIDs: Set<Favorite.ID> = []
        /// Browsing into a favorited folder pushes here, same shape as `BrowseTabFeature`:
        /// this keeps navigation inside the Favorites tab rather than jumping to Browse.
        public var path = StackState<BrowseFeature.State>()
        /// Folders left by going back, nearest last, so Forward (⌘]) can reopen them. Opening
        /// anything else clears it, as in Finder.
        public var forwardStack: [BrowseFeature.State] = []

        public init(serverURL: URL) {
            self.serverURL = serverURL
            @Dependency(\.cacheScope) var cacheScopeSource
            cacheScope = cacheScopeSource.current()
            // Paint the last saved copy synchronously at construction, so the very first frame of
            // the Favorites tab already shows the cached list instead of a skeleton. Without this
            // the cache is only painted from `onAppear` (a `.task`, so it runs after the first
            // render) and a hung fetch to an unreachable server (e.g. a LAN address off the LAN)
            // leaves the tab blank the whole time it times out. `phase` stays `.idle` so
            // `onAppear` still refetches (stale-while-revalidate); `dataSource` stays `.live` so an
            // online refetch doesn't flash a "saved copy" banner.
            @Dependency(\.jsonCacheStore) var jsonCacheStore
            if let cached = ListCache.load(
                jsonCacheStore,
                FavoritesFeature.cacheNamespace,
                serverURL: serverURL,
                scope: cacheScope,
                as: [Favorite].self
            ) {
                favorites = IdentifiedArrayOf.firstWins(cached.value.sorted { $0.position < $1.position })
            }
        }

        /// Favorites are shown in the user's own order (`position`, drag to reorder): the
        /// only transform here is the search filter. `favorites` is kept in `position` order
        /// by `load` and every reorder response.
        public var displayedFavorites: [Favorite] {
            let term = SearchTerm(searchQuery)
            guard !term.isEmpty else { return Array(favorites) }
            return favorites.filter { term.matches($0.displayName) }
        }

        /// Drag reorder only makes sense over the full, unfiltered list.
        public var canReorder: Bool {
            searchQuery.isEmpty && !isSelecting
        }

        /// True once the term is long enough for the server, so the view swaps the favorites list
        /// for file results. A shorter term filters the favorites by name instead.
        public var isSearching: Bool {
            SearchTerm(searchQuery).isSearchable
        }

        /// Typed, but too short for the server: the favorites are filtered by name and a hint
        /// says how many characters the file search needs.
        public var isSearchTermTooShort: Bool {
            SearchTerm(searchQuery).isTooShort
        }

        /// A file search for the typed term is waiting or running, whatever is on screen.
        public var isSearchPending: Bool {
            isSearching && searchPhase == .loading
        }

        public var hasNoMatchingFavorites: Bool {
            isSearchTermTooShort && displayedFavorites.isEmpty
        }

        /// File search results with hidden entries dropped unless the preference is on.
        /// `displayedSearchResults` split into what is on this device and what is only on the server.
        public var searchResultSections: SearchResultSections {
            SearchResultSections(displayedSearchResults, onDeviceIDs: searchOnDeviceIDs)
        }

        public var displayedSearchResults: [SearchResultItem] {
            let visible = visibleSearchResults
            guard !selectedSearchCategories.isEmpty else { return visible }
            return visible.filter { selectedSearchCategories.contains(BrowseFeature.State.category(of: $0)) }
        }

        public var availableSearchCategories: [FileCategory] {
            FileCategory.present(in: visibleSearchResults)
        }

        public var searchCategoryCounts: [FileCategory: Int] {
            FileCategory.counts(in: visibleSearchResults)
        }

        private var visibleSearchResults: [SearchResultItem] {
            guard let fileSearchResults else { return [] }
            return fileSearchResults.filter { shouldShowHiddenFiles || !isHiddenFileName($0.name) }
        }

        public var shouldShowHiddenFiles: Bool {
            preferences.shouldShowHiddenFiles
        }

        public var tableSelection: Set<Favorite.ID> = []
        public var infoItem: FileItem?
        public var infoMetadata: FileMetadata?
        public var infoUsage: StorageUsage?
        public var infoPhase: DataPhase = .idle
        /// Owner, group and mode of the inspected favorite; nil until the permissions endpoint answers or when it
        /// fails.
        var infoPermissions: FilePermissions?
        /// The links the user shares, for the inspector's rows; nil until they load or when they fail.
        var sharedLinks: [Share]?
        /// Bumped when a link is created or changed anywhere, so the inspector reads them again.
        @Shared(.inMemory(SharedFeature.revisionKey)) var shareLinksRevision = 0
        @Presents var shareLink: CreateShareLinkFeature.State?

        public var infoErrorMessage: String? {
            infoPhase.errorMessage
        }

        var infoFavorite: Favorite? {
            infoItem.flatMap { item in favorites.first { $0.path == item.id } }
        }
    }

    public enum Action: Equatable, Sendable {
        case onAppear
        case refreshButtonTapped
        case favoritesResponse(Result<[Favorite], FilesClientError>)
        /// The saved list read off the main actor after an offline failure, `nil` when none is stored.
        case offlineFavoritesResolved(cached: [Favorite]?, fetchedAt: Date?, error: FilesClientError)
        /// The saved list read off the main actor to paint a first load.
        case cachedFavoritesPainted([Favorite])
        case offlineAvailabilityRequested
        case offlineRunPhaseChanged(OfflineDownloadProgress.Phase)
        case offlineAvailabilityComputed(all: Set<Favorite.ID>, pinned: Set<Favorite.ID>)
        case offlineToggleTapped(Favorite)
        /// Pins the selected favorites' folders, or, when they all are offline, asks to unpin them.
        case bulkOfflineTapped
        case offlineRemovalConfirmed
        case offlineRemovalCancelled
        case rowTapped(Favorite)
        case removeTapped(Favorite)
        case removeResponse(Favorite.ID, Result<Bool, FilesClientError>)
        case editTapped(Favorite)
        case editSheet(PresentationAction<FavoriteEditFeature.Action>)
        case favoritesMoved(IndexSet, Int)
        case reorderResponse(Result<[Favorite], FilesClientError>)
        case searchQueryChanged(String)
        case fileSearchResponse(Result<[SearchResultItem], FilesClientError>, term: String)
        case searchRetryTapped
        case searchCategoryToggled(FileCategory)
        case searchFilterCleared
        /// The results changed, or what is kept offline did: find which results are on the device.
        case computeSearchOnDevice
        case searchOnDeviceComputed(Set<String>)
        case viewSharesFromPreviewTapped
        case searchResultTapped(SearchResultItem)
        /// A search result's Show in Enclosing Folder: pushes the folder it lives in, keeping the
        /// search under it to come back to.
        case searchResultEnclosingFolderTapped(SearchResultItem)
        case previewHost(PresentationAction<BrowseFeature.Action>)
        case selectModeToggled
        case preferenceToggled(UserPreferenceKey, Bool)
        case itemSelectionToggled(Favorite.ID)
        case selectionSwept(Set<Favorite.ID>)
        case selectAllTapped
        case deselectAllTapped
        case bulkRemoveTapped
        case bulkRemoveCancelled
        case bulkRemoveConfirmed
        case bulkRemoveResponse(removedPaths: [String], attempted: Int)
        case path(StackActionOf<BrowseFeature>)
        /// Mac ⌘[: leave the visible folder for the screen under it.
        case goBack
        /// Mac ⌘↑: open the folder that contains the visible one, back to the list from a
        /// favorite's own folder.
        case goToEnclosingFolder
        /// Mac ⌘]: reopen the folder last left by going back.
        case goForward
        case directoryOpenRequested(path: String, title: String)
        /// Re-fetches every pushed subfolder currently on the live navigation stack: sent
        /// when the app becomes active again after being backgrounded.
        case pathStackRefreshRequested
        /// Refetches only the pushed screens whose `directoryPath` equals `path`. Sent after
        /// an upload finishes so just the affected folder reloads.
        case refreshDirectory(path: String)
        /// A download landed: recompute the "available offline" badges on pushed folders.
        case offlineAvailabilityChanged
        case tableSelectionChanged(Set<Favorite.ID>)
        case infoSelectionTapped
        case infoTapped(Favorite)
        case infoDismissed
        case infoPermissionsRequested
        case infoPermissionsLoaded(FilePermissions?)
        case sharedLinksRequested
        case sharedLinksLoaded([Share]?)
        case infoShareTapped
        case shareLink(PresentationAction<CreateShareLinkFeature.Action>)
        case infoMetadataResponse(Result<FileMetadata, FilesClientError>)
        case infoUsageResponse(Result<StorageUsage, FilesClientError>)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case openTrashTapped
            case favoritesChanged
            case openDownloadsTapped
            case goToSharedTab
            case uploadRequested([PendingUpload])
            case downloadRequested([FileItem])
            case offlinePinRequested([FileItem])
            case offlineUnpinRequested(path: String)
            case saveRequested([DownloadSaveRequest])
        }
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.jsonCacheStore) var jsonCacheStore
    @Dependency(\.offlineFileStore) var offlineFileStore
    @Dependency(\.directoryCacheStore) var directoryCacheStore
    @Dependency(\.continuousClock) var clock
    @Dependency(\.date) var date

    static let cacheNamespace = "favorites"

    enum CancelID: Hashable { case reorder, load, remove(Favorite.ID), search, offlineAvailability,
                                   searchOnDevice, info, infoPermissions, sharedLinks
    }

    enum Constants {
        static let searchLimit = 100
    }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce(reduceFavorites)
            .forEach(\.path, action: \.path) {
                BrowseFeature()
            }
            .ifLet(\.$editSheet, action: \.editSheet) {
                FavoriteEditFeature()
            }
            .ifLet(\.$previewHost, action: \.previewHost) {
                BrowseFeature()
            }
            .ifLet(\.$shareLink, action: \.shareLink) {
                CreateShareLinkFeature()
            }
    }
}

extension Favorite {
    /// The favorite's folder as an item, for the offline engine, which only needs its path and kind.
    var folderItem: FileItem {
        let components = path.split(separator: "/", omittingEmptySubsequences: true)
        return FileItem(
            name: components.last.map(String.init) ?? path,
            path: components.dropLast().joined(separator: "/"),
            dateModified: updatedAt,
            size: 0,
            kind: FileItem.directoryKind
        )
    }
}
