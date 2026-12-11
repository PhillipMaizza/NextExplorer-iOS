import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import NetworkClient

@Reducer
public struct BrowseSearchFeature {
    public struct State: Equatable {
        var searchQuery = ""
        var searchScope: BrowseFeature.SearchScope = .thisFolder
        var elsewherePhase: DataPhase = .idle
        var elsewhereResults: [SearchResultItem] = []
        var volumeSearch = BrowseFeature.VolumeSearch()
        var searchResults: IdentifiedArrayOf<SearchResultItem>?
        var searchPhase: DataPhase = .idle
        var searchAnsweredTerm: String?
        var searchSavedItems: [String: FileItem]?
        var searchOnDeviceIDs: Set<String> = []
        var selectedSearchCategories: Set<FileCategory> = []
        var searchLimit = FilesClient.searchLimitSteps[0]
        var searchShortfall: SearchShortfall?
        var serverURL: URL
        var cacheScope: String
        var directoryPath: String
        var items: IdentifiedArrayOf<FileItem> = []
        var favoritePaths: Set<String> = []
        var shouldShowHiddenFiles = false
    }

    public enum Action: Equatable, Sendable {
        case searchQueryChanged(String)
        case searchScopeChanged(BrowseFeature.SearchScope)
        case searchCategoryToggled(FileCategory)
        case searchFilterCleared
        case searchShowMoreTapped
        /// Retry under a search that could not answer: asks again at once.
        case searchRetryTapped
        /// The listings saved below the search's folder, read off the main actor.
        case searchSavedItemsLoaded([FileItem])
        case searchResultsResponse(Result<SearchPage, FilesClientError>, term: String)
        case searchElsewhereResponse(Result<SearchPage, FilesClientError>, term: String)
        case searchVolumesResponse(Result<SearchPage, FilesClientError>, term: String)
        case searchVolumesShowMoreTapped
        /// The results changed, or what is kept offline did: find which results are on the device.
        case searchOnDeviceInputsChanged
        case searchOnDeviceComputed(Set<String>)
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.continuousClock) var clock
    @Dependency(\.directoryCacheStore) var directoryCacheStore
    @Dependency(\.offlineFileStore) var offlineFileStore

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce(reduceSearch)
    }

    func reduceSearch(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .searchQueryChanged(query):
            // A focus change or keyboard dismiss resends the same text through the field's
            // binding, and a typed space leaves the term the server reads unchanged; rerunning
            // `search` would reset results to the local prefill and refetch, flashing the
            // list. Only a new term searches again; the pending one keeps its debounce.
            let isNewTerm = SearchTerm(query) != SearchTerm(state.searchQuery)
            state.searchQuery = query
            guard isNewTerm else { return .none }
            state.searchLimit = FilesClient.searchLimitSteps[0]
            state.volumeSearch.limit = FilesClient.searchLimitSteps[0]
            return search(&state)

        case let .searchScopeChanged(scope):
            guard scope != state.searchScope else { return .none }
            state.searchScope = scope
            state.searchLimit = FilesClient.searchLimitSteps[0]
            state.volumeSearch = BrowseFeature.VolumeSearch()
            // Another folder to search from: what was saved below the old one says nothing.
            state.searchSavedItems = nil
            return .merge(.cancel(id: state.cancelID(.searchSavedItems)), search(&state, isDebounced: false))

        case .searchShowMoreTapped:
            guard state.canShowMoreSearchResults else { return .none }
            state.searchLimit = FilesClient.searchLimitSteps.first { $0 > state.searchLimit } ?? state.searchLimit
            state.searchPhase = .loading
            return fetchSearchResults(state, isDebounced: false)

        case .searchRetryTapped:
            return refreshSearch(&state)

        default:
            return reduceVolumes(&state, action)
        }
    }

    func reduceVolumes(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .searchVolumesShowMoreTapped:
            guard state.volumeSearch.canShowMore, state.volumeSearch.phase != .loading else { return .none }
            let steps = FilesClient.searchLimitSteps
            state.volumeSearch.limit = steps.first { $0 > state.volumeSearch.limit } ?? state.volumeSearch.limit
            state.volumeSearch.phase = .loading
            return fetchVolumeResults(state, isDebounced: false)

        case let .searchVolumesResponse(_, term)
            where term != SearchTerm(state.searchQuery).text || !state.isSearchingMyFilesAndVolumes:
            return .none

        case let .searchVolumesResponse(.success(page), _):
            state.volumeSearch.phase = .loaded
            state.volumeSearch.results = Array(
                IdentifiedArrayOf.firstWins(page.items)
            )
            state.volumeSearch.shortfall = SearchShortfall(page)
            return .none

        case let .searchVolumesResponse(.failure(error), _):
            state.volumeSearch.results = []
            state.volumeSearch.shortfall = nil
            state.volumeSearch.phase = Self.meansNoVolumes(error) ? .loaded : .failed(searchFailureMessage(error))
            return .none

        default:
            return reduceFilters(&state, action)
        }
    }

    func reduceFilters(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .searchSavedItemsLoaded(items):
            savedSearchItemsLoaded(items, state: &state)
            return .none

        case let .searchCategoryToggled(category):
            state.selectedSearchCategories.formSymmetricDifference([category])
            return .none

        case .searchFilterCleared:
            state.selectedSearchCategories = []
            return .none

        case .searchOnDeviceInputsChanged:
            return .searchOnDevice(
                (state.searchResults?.elements ?? []) + state.volumeSearch.results,
                ids: &state.searchOnDeviceIDs,
                store: offlineFileStore.pinned(to: state.cacheScope),
                cancelID: state.cancelID(.searchOnDevice)
            ) { .searchOnDeviceComputed($0) }

        case let .searchOnDeviceComputed(ids):
            state.searchOnDeviceIDs = ids
            return .none

        default:
            return reduceResults(&state, action)
        }
    }

    func reduceResults(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .searchResultsResponse(_, term) where term != SearchTerm(state.searchQuery).text:
            return state.searchPhase == .loading ? fetchSearchResults(state, isDebounced: false) : .none

        case let .searchResultsResponse(.success(page), term):
            state.searchPhase = .loaded
            state.elsewherePhase = .idle
            state.elsewhereResults = []
            state.searchResults = IdentifiedArrayOf.firstWins(page.items)
            state.searchAnsweredTerm = term
            state.searchShortfall = SearchShortfall(page)
            // Drop any selected category the new results no longer contain, so the filter
            // can't strand the list on an empty set the sheet doesn't even offer.
            state.selectedSearchCategories.formIntersection(Set(state.availableSearchCategories))
            return searchElsewhereIfEmpty(&state, page: page, term: term)

        case let .searchResultsResponse(.failure(error), term):
            // Said under the results with Retry, otherwise a network blip during a search is
            // indistinguishable from a genuine empty result.
            state.searchPhase = .failed(searchFailureMessage(error))
            // Offline, the saved listings stand in (read now if this search has not yet).
            let readSaved = loadSavedSearchItemsIfNeeded(state)
            // This term's own answer (a failed refresh or Show more) stays; an earlier term's
            // gives way to this term's instant matches.
            guard state.searchAnsweredTerm != term else { return readSaved }
            state.searchResults = Self.instantMatches(state, query: term)
            state.searchAnsweredTerm = nil
            state.searchShortfall = nil
            return readSaved

        default:
            return reduceElsewhere(&state, action)
        }
    }

    func reduceElsewhere(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .searchElsewhereResponse(_, term)
            where term != SearchTerm(state.searchQuery).text || state.elsewherePhase != .loading:
            return .none

        case let .searchElsewhereResponse(.success(page), _):
            let folderPrefix = state.directoryPath + "/"
            state.elsewhereResults = page.items.filter { !$0.id.hasPrefix(folderPrefix) }
            state.elsewherePhase = .loaded
            return .none

        case let .searchElsewhereResponse(.failure(error), _):
            state.elsewherePhase = .failed(searchFailureMessage(error))
            return .none

        default:
            return .none
        }
    }

    static func meansNoVolumes(_ error: FilesClientError) -> Bool {
        switch error {
        case .forbidden, .offline, .server(statusCode: HTTPStatus.notFound),
             .serverMessage(statusCode: HTTPStatus.notFound, _): true
        default: false
        }
    }
}

extension BrowseSearchFeature.State {
    func cancelID(_ id: BrowseFeature.CancelID) -> BrowseFeature.ScreenCancelID {
        BrowseFeature.ScreenCancelID(directoryPath: directoryPath, id: id)
    }

    var isSearchOffline: Bool {
        searchPhase == .failed(FilesClientError.offline.userMessage)
    }

    var mayAnswerFromSavedListings: Bool {
        SearchTerm(searchQuery).isTooShort || isSearchOffline
    }

    var isShowingSearchAnswer: Bool {
        searchAnsweredTerm != nil && searchResults?.isEmpty == false
    }

    var canShowMoreSearchResults: Bool {
        guard case .firstOnly = searchShortfall else { return false }
        return searchLimit < (FilesClient.searchLimitSteps.last ?? searchLimit)
    }

    var isSearchingMyFilesAndVolumes: Bool {
        effectiveSearchScope == .everywhere
            && directoryPath.split(separator: "/").first.map(String.init) == PersonalSpace.rootPath
    }

    var folderDepth: Int {
        directoryPath.split(separator: "/").count
    }

    var canWidenSearch: Bool {
        folderDepth > 0 && searchScope == .thisFolder
    }

    var effectiveSearchScope: BrowseFeature.SearchScope {
        folderDepth == 0 ? .everywhere : searchScope
    }

    var searchBasePath: String {
        if isSearchingMyFilesAndVolumes {
            return PersonalSpace.rootPath
        }
        return effectiveSearchScope == .everywhere ? "" : directoryPath
    }

    var visibleSearchResults: [SearchResultItem] {
        guard let searchResults else { return [] }
        return shouldShowHiddenFiles
            ? searchResults.elements
            : searchResults.filter { !isHiddenFileName($0.name) }.elements
    }

    var visibleVolumeResults: [SearchResultItem] {
        shouldShowHiddenFiles
            ? volumeSearch.results
            : volumeSearch.results.filter { !isHiddenFileName($0.name) }
    }

    var availableSearchCategories: [FileCategory] {
        FileCategory.present(in: visibleSearchResults + visibleVolumeResults)
    }
}

extension BrowseFeature.State {
    var searchContext: BrowseSearchFeature.State {
        get {
            BrowseSearchFeature.State(
                searchQuery: searchQuery,
                searchScope: searchScope,
                elsewherePhase: elsewherePhase,
                elsewhereResults: elsewhereResults,
                volumeSearch: volumeSearch,
                searchResults: searchResults,
                searchPhase: searchPhase,
                searchAnsweredTerm: searchAnsweredTerm,
                searchSavedItems: searchSavedItems,
                searchOnDeviceIDs: searchOnDeviceIDs,
                selectedSearchCategories: selectedSearchCategories,
                searchLimit: searchLimit,
                searchShortfall: searchShortfall,
                serverURL: serverURL,
                cacheScope: cacheScope,
                directoryPath: directoryPath,
                items: items,
                favoritePaths: favoritePaths,
                shouldShowHiddenFiles: preferences.shouldShowHiddenFiles
            )
        }
        set {
            searchQuery = newValue.searchQuery
            searchScope = newValue.searchScope
            elsewherePhase = newValue.elsewherePhase
            elsewhereResults = newValue.elsewhereResults
            volumeSearch = newValue.volumeSearch
            searchResults = newValue.searchResults
            searchPhase = newValue.searchPhase
            searchAnsweredTerm = newValue.searchAnsweredTerm
            searchSavedItems = newValue.searchSavedItems
            searchOnDeviceIDs = newValue.searchOnDeviceIDs
            selectedSearchCategories = newValue.selectedSearchCategories
            searchLimit = newValue.searchLimit
            searchShortfall = newValue.searchShortfall
        }
    }
}
