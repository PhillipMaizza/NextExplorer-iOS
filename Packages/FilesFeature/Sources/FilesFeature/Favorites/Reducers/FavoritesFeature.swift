import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSettings
import FilesShareLinks
import FilesSupport
import FilesTransfers
import FolderPickerFeature
import Foundation
import Localization

@Reducer
public struct FavoritesFeature {
    @ObservableState
    public struct State: Equatable {
        var serverURL: URL
        @Shared(.inMemory(UserPreferences.sharedKey)) var preferences = UserPreferences()
        let cacheScope: String
        var favorites: IdentifiedArrayOf<Favorite> = []
        /// The load lifecycle: `.idle` → `.loading` → `.loaded` / `.failed`. Drives the
        /// skeleton (`.loading` with no data) and the full screen error (`.failed`).
        var phase: DataPhase = .idle
        var failureDetails = FailureDetails.hidden
        /// A failed remove/reorder, or a refresh failure over an already populated list,
        /// surfaced as a toast rather than the full screen `phase.errorMessage`.
        var actionErrorMessage: String?

        var errorMessage: String? {
            phase.errorMessage
        }

        var dataSource: CachedListSource = .live
        /// Ids of favorites whose folder is available offline, i.e. it is a pinned root or sits
        /// under one (so a downloaded subfolder favorite is flagged too). Drives the download
        /// badge on the row, mirroring `BrowseFeature.offlineItemIDs`.
        var offlineFavoriteIDs: Set<Favorite.ID> = []
        @Shared(.inMemory(LaunchFolder.sharedKey)) var launchFolder: String?
        /// The favorites whose folder is itself pinned, the only ones the toggle can unpin.
        var offlinePinnedFavoriteIDs: Set<Favorite.ID> = []
        var offlineRemoval: OfflineRemovalRequest?

        var selectedOfflineAction: OfflineBulkAction? {
            OfflineBulkAction.resolve(
                selectedIDs: favorites.filter { selectedFavoriteIDs.contains($0.id) }.map(\.id),
                offlineIDs: offlineFavoriteIDs
            )
        }

        var visibleFavoriteIDs: Set<Favorite.ID> {
            isSearching ? [] : Set(displayedFavorites.map(\.id))
        }

        var isAllSelected: Bool {
            !displayedFavorites.isEmpty && selectedFavoriteIDs.count == displayedFavorites.count
        }

        var canActOnSelection: Bool {
            dataSource == .live || selectedOfflineAction == .remove
        }

        var search: FavoriteSearchFeature.State
        @Presents var editSheet: FavoriteEditFeature.State?
        /// A `BrowseFeature` scoped to a search hit's parent folder, presented as a full screen
        /// preview cover over the results: so tapping a file result opens it directly (no visible
        /// folder navigation) and dismissing returns straight to the results. Reuses Browse's whole
        /// preview subsystem rather than duplicating it.
        var previewCover = PreviewCoverFeature.State()
        var isSelecting = false
        var selectedFavoriteIDs: Set<Favorite.ID> = []
        var bulkRemovePhase: ConfirmPhase = .idle
        var removingIDs: Set<Favorite.ID> = []
        /// Browsing into a favorited folder pushes here, same shape as `BrowseTabFeature`:
        /// this keeps navigation inside the Favorites tab rather than jumping to Browse.
        var stack: BrowseStackFeature.State

        init(serverURL: URL) {
            self.serverURL = serverURL
            stack = BrowseStackFeature.State(serverURL: serverURL, origin: .favorites)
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
            let cached = ListCache.load(
                jsonCacheStore,
                FavoritesFeature.cacheNamespace,
                serverURL: serverURL,
                scope: cacheScope,
                as: [Favorite].self
            )
            let cachedFavorites = IdentifiedArrayOf.firstWins(cached?.value.sorted { $0.position < $1.position } ?? [])
            favorites = cachedFavorites
            search = FavoriteSearchFeature.State(
                serverURL: serverURL,
                cacheScope: cacheScope,
                favoritePaths: cachedFavorites.map(\.path)
            )
        }

        /// Favorites are shown in the user's own order (`position`, drag to reorder): the
        /// only transform here is the search filter. `favorites` is kept in `position` order
        /// by `load` and every reorder response.
        var displayedFavorites: [Favorite] {
            let term = SearchTerm(search.searchQuery)
            guard !term.isEmpty else { return Array(favorites) }
            return favorites.filter { term.matches($0.displayName) }
        }

        /// Drag reorder only makes sense over the full, unfiltered list.
        var canReorder: Bool {
            search.searchQuery.isEmpty && !isSelecting
        }

        /// True once the term is long enough for the server, so the view swaps the favorites list
        /// for file results. A shorter term filters the favorites by name instead.
        var isSearching: Bool {
            SearchTerm(search.searchQuery).isSearchable
        }

        /// Typed, but too short for the server: the favorites are filtered by name and a hint
        /// says how many characters the file search needs.
        var isSearchTermTooShort: Bool {
            SearchTerm(search.searchQuery).isTooShort
        }

        /// A file search for the typed term is waiting or running, whatever is on screen.
        var isSearchPending: Bool {
            isSearching && search.searchPhase == .loading
        }

        var isTooShortHintOverResults: Bool {
            isSearchTermTooShort && !hasNoMatchingFavorites
        }

        var hasNoMatchingFavorites: Bool {
            isSearchTermTooShort && displayedFavorites.isEmpty
        }

        var noResultsMessage: String {
            hasNoMatchingFavorites
                ? "\(L10n.EmptyGuide.searchNoMatchesTitle(search.searchQuery)). \(SearchHint.tooShort)"
                : L10n.EmptyState.noSearchMatches(search.searchQuery)
        }

        /// File search results with hidden entries dropped unless the preference is on.
        /// `displayedSearchResults` split into what is on this device and what is only on the server.
        var searchResultSections: SearchResultSections {
            SearchResultSections(displayedSearchResults, onDeviceIDs: search.searchOnDeviceIDs)
        }

        var displayedSearchResults: [SearchResultItem] {
            let visible = search.visibleSearchResults
            guard !search.selectedSearchCategories.isEmpty else { return visible }
            return visible.filter { search.selectedSearchCategories.contains(BrowseFeature.State.category(of: $0)) }
        }

        var availableSearchCategories: [FileCategory] {
            search.availableSearchCategories
        }

        var searchCategoryCounts: [FileCategory: Int] {
            FileCategory.counts(in: search.visibleSearchResults)
        }

        var shouldShowHiddenFiles: Bool {
            preferences.shouldShowHiddenFiles
        }

        var tableSelection: Set<Favorite.ID> = []
        var infoItem: FileItem?
        var infoMetadata: FileMetadata?
        var infoUsage: StorageUsage?
        var infoPhase: DataPhase = .idle
        /// Owner, group and mode of the inspected favorite; nil until the permissions endpoint answers or when it
        /// fails.
        var infoPermissions: FilePermissions?
        /// The links the user shares, for the inspector's rows; nil until they load or when they fail.
        var sharedLinks: [Share]?
        /// Bumped when a link is created or changed anywhere, so the inspector reads them again.
        @Shared(.inMemory(ShareLinksRevision.key)) var shareLinksRevision = 0
        @Presents var shareLink: CreateShareLinkFeature.State?

        var infoErrorMessage: String? {
            infoPhase.errorMessage
        }

        var infoFavorite: Favorite? {
            infoItem.flatMap { item in favorites.first { $0.path == item.id } }
        }
    }

    public enum Action: Equatable, Sendable {
        case onAppear
        case refreshButtonTapped
        case failureDetailsButtonTapped
        case favoritesResponse(Result<[Favorite], FilesClientError>)
        /// The saved list read off the main actor after an offline failure, `nil` when none is stored.
        case offlineFavoritesResolved(cached: [Favorite]?, fetchedAt: Date?, error: FilesClientError)
        /// The saved list read off the main actor to paint a first load.
        case cachedFavoritesPainted([Favorite])
        case offlineAvailabilityRequested
        case offlineRunPhaseChanged(OfflineDownloadProgress.Phase)
        case offlineAvailabilityComputed(all: Set<Favorite.ID>, pinned: Set<Favorite.ID>)
        case offlineToggleButtonTapped(Favorite)
        case launchFolderToggleButtonTapped(path: String)
        /// Pins the selected favorites' folders, or, when they all are offline, asks to unpin them.
        case bulkOfflineButtonTapped
        case offlineRemovalConfirmed
        case offlineRemovalCancelled
        case rowButtonTapped(Favorite)
        case removeButtonTapped(Favorite)
        case removeResponse(Favorite.ID, Result<Bool, FilesClientError>)
        case editButtonTapped(Favorite)
        case editSheet(PresentationAction<FavoriteEditFeature.Action>)
        case favoritesMoved(IndexSet, Int)
        case reorderResponse(Result<[Favorite], FilesClientError>)
        case search(FavoriteSearchFeature.Action)
        case searchResultButtonTapped(SearchResultItem)
        /// A search result's Show in Enclosing Folder: pushes the folder it lives in, keeping the
        /// search under it to come back to.
        case searchResultEnclosingFolderButtonTapped(SearchResultItem)
        case previewCover(PreviewCoverFeature.Action)
        case selectModeToggled
        case preferenceToggled(UserPreferenceKey, Bool)
        case itemSelectionToggled(Favorite.ID)
        case selectionSwept(Set<Favorite.ID>)
        case selectAllButtonTapped
        case deselectAllButtonTapped
        case bulkRemoveButtonTapped
        case bulkRemoveCancelled
        case bulkRemoveConfirmed
        case bulkRemoveResponse(removedPaths: [String], attempted: Int)
        case stack(BrowseStackFeature.Action)
        /// A download landed: find the on device search results again.
        case offlineAvailabilityChanged
        case tableSelectionChanged(Set<Favorite.ID>)
        case infoSelectionButtonTapped
        case infoButtonTapped(Favorite)
        case infoDismissed
        case closeInspectorRequested
        case infoPermissionsRequested
        case infoPermissionsLoaded(FilePermissions?)
        case sharedLinksRequested
        case sharedLinksLoaded([Share]?)
        case infoShareButtonTapped
        case shareLink(PresentationAction<CreateShareLinkFeature.Action>)
        case infoMetadataResponse(Result<FileMetadata, FilesClientError>)
        case infoUsageResponse(Result<StorageUsage, FilesClientError>)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case openTrashButtonTapped
            case favoritesChanged
            case launchFolderToggleRequested(path: String)
            case launchFolderInfoRequested
            case openDownloadsButtonTapped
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

    enum CancelID: Hashable { case reorder, load, remove(Favorite.ID), offlineAvailability,
                                   info, infoPermissions, sharedLinks
    }

    init() {}

    public var body: some ReducerOf<Self> {
        Scope(state: \.search, action: \.search) { FavoriteSearchFeature() }
        Scope(state: \.previewCover, action: \.previewCover) { PreviewCoverFeature() }
        Scope(state: \.stack, action: \.stack) { BrowseStackFeature() }
        Reduce(reduceFavorites)
            .ifLet(\.$editSheet, action: \.editSheet) {
                FavoriteEditFeature()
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
