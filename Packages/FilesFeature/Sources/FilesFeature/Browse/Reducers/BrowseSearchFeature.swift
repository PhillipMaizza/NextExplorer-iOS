import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import Foundation
import NetworkClient

@Reducer
public struct BrowseSearchFeature {
    public struct State: Equatable, Sendable, BrowseScreenScoped {
        var searchQuery = ""
        var searchScope: BrowseFeature.SearchScope = .thisFolder
        var elsewherePhase: DataPhase = .idle
        var elsewhereResults: [SearchResultItem] = []
        var volumeSearch = BrowseFeature.VolumeSearch()
        var searchResults: IdentifiedArrayOf<SearchResultItem>?
        var searchPhase: DataPhase = .idle
        var searchAnsweredTerm: String?
        var searchAnsweredScope = BrowseFeature.SearchScope.thisFolder
        var searchSavedItems: [String: FileItem]?
        var searchOnDeviceIDs: Set<String> = []
        var selectedSearchCategories: Set<FileCategory> = []
        var searchLimit = FilesClient.searchLimitSteps[0]
        var searchShortfall: SearchShortfall?
        let serverURL: URL
        let cacheScope: String
        let directoryPath: String
        var inputs = Inputs()
    }

    public enum Start: Equatable, Sendable {
        case typed
        case decided
    }

    public struct Inputs: Equatable, Sendable {
        var items: IdentifiedArrayOf<FileItem> = []
        var favoritePaths: Set<String> = []
        var shouldShowHiddenFiles = false
    }

    public enum Action: Equatable, Sendable {
        case inputsProvided(Inputs, start: Start)
        case listingChanged(Inputs)
        case refreshRequested
        case queryCleared
        case resultsDropped(Set<String>)
        case hitRenamed(from: String, to: FileItem)
        case onDeviceTakenOff(paths: [String])
        case onDeviceMarked(String)
        case delegate(Delegate)
        case searchQueryChanged(String)
        case searchScopeChanged(BrowseFeature.SearchScope)
        case searchCategoryToggled(FileCategory)
        case searchFilterCleared
        case searchShowMoreButtonTapped
        /// Retry under a search that could not answer: asks again at once.
        case searchRetryButtonTapped
        /// The listings saved below the search's folder, read off the main actor.
        case searchSavedItemsLoaded([FileItem])
        case searchResultsResponse(Result<SearchPage, FilesClientError>, term: String)
        case searchElsewhereResponse(Result<SearchPage, FilesClientError>, term: String)
        case searchVolumesResponse(Result<SearchPage, FilesClientError>, term: String)
        case searchVolumesShowMoreButtonTapped
        /// The results changed, or what is kept offline did: find which results are on the device.
        case searchOnDeviceInputsChanged
        case searchOnDeviceComputed(Set<String>)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case inputsWanted(Start)
        }
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.continuousClock) var clock
    @Dependency(\.directoryCacheStore) var directoryCacheStore
    @Dependency(\.offlineFileStore) var offlineFileStore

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
            return .send(.delegate(.inputsWanted(.typed)))

        case let .searchScopeChanged(scope):
            guard scope != state.searchScope else { return .none }
            state.searchScope = scope
            state.searchLimit = FilesClient.searchLimitSteps[0]
            state.volumeSearch = BrowseFeature.VolumeSearch()
            // Another folder to search from: what was saved below the old one says nothing.
            state.searchSavedItems = nil
            return .merge(.cancel(id: state.cancelID(.searchSavedItems)), .send(.delegate(.inputsWanted(.decided))))

        case .searchShowMoreButtonTapped:
            guard let limit = state.searchShortfall.widerLimit(than: state.searchLimit) else { return .none }
            state.searchLimit = limit
            state.searchPhase = .loading
            return fetchSearchResults(state, isDebounced: false)

        case .searchRetryButtonTapped:
            return refreshSearch(&state)

        default:
            return reduceScreenEdits(&state, action)
        }
    }

    func reduceScreenEdits(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .inputsProvided(inputs, start):
            state.inputs = inputs
            return search(&state, isDebounced: start == .typed)

        case let .listingChanged(inputs):
            state.inputs = inputs
            listingChanged(&state)
            return .none

        case .refreshRequested:
            return refreshSearch(&state)

        case .queryCleared:
            state.searchQuery = ""
            return search(&state)

        case let .resultsDropped(ids):
            state.searchResults?.removeAll { ids.contains($0.id) }
            state.elsewhereResults.removeAll { ids.contains($0.id) }
            state.searchOnDeviceIDs.subtract(ids)
            return .none

        case let .hitRenamed(originalID, renamed):
            renameHit(&state, from: originalID, to: renamed)
            return .none

        case let .onDeviceTakenOff(paths):
            state.searchOnDeviceIDs = state.searchOnDeviceIDs.filter { !BrowseFeature.isTakenOff($0, by: paths) }
            return .none

        case let .onDeviceMarked(id):
            state.searchOnDeviceIDs.insert(id)
            return .none

        case .delegate:
            return .none

        default:
            return reduceVolumes(&state, action)
        }
    }

    func reduceVolumes(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .searchVolumesShowMoreButtonTapped:
            guard state.volumeSearch.phase != .loading,
                  let limit = state.volumeSearch.shortfall.widerLimit(than: state.volumeSearch.limit)
            else { return .none }
            state.volumeSearch.limit = limit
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
            state.searchAnsweredScope = state.searchScope
            state.searchShortfall = SearchShortfall(page)
            // Drop any selected category the new results no longer contain, so the filter
            // can't strand the list on an empty set the sheet doesn't even offer.
            state.selectedSearchCategories
                .formIntersection(Set(
                    state
                        .availableSearchCategories(showingHidden: state.inputs.shouldShowHiddenFiles)
                ))
            return searchElsewhereIfEmpty(&state, page: page, term: term)

        case let .searchResultsResponse(.failure(error), term):
            // Said under the results with Retry, otherwise a network blip during a search is
            // indistinguishable from a genuine empty result.
            state.searchPhase = .failed(searchFailureMessage(error))
            // Offline, the saved listings stand in (read now if this search has not yet).
            let readSaved = loadSavedSearchItemsIfNeeded(state)
            // This term's own answer (a failed refresh or Show more) stays; an earlier term's
            // gives way to this term's instant matches.
            guard state.searchAnsweredTerm != term || state.searchAnsweredScope != state.searchScope else {
                return readSaved
            }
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
    var items: IdentifiedArrayOf<FileItem> {
        inputs.items
    }

    var favoritePaths: Set<String> {
        inputs.favoritePaths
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
        searchShortfall.widerLimit(than: searchLimit) != nil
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

    func visibleSearchResults(showingHidden shouldShowHiddenFiles: Bool) -> [SearchResultItem] {
        guard let searchResults else { return [] }
        return shouldShowHiddenFiles
            ? searchResults.elements
            : searchResults.filter { !isHiddenFileName($0.name) }.elements
    }

    func visibleElsewhereResults(showingHidden shouldShowHiddenFiles: Bool) -> [SearchResultItem] {
        shouldShowHiddenFiles ? elsewhereResults : elsewhereResults.filter { !isHiddenFileName($0.name) }
    }

    func visibleVolumeResults(showingHidden shouldShowHiddenFiles: Bool) -> [SearchResultItem] {
        shouldShowHiddenFiles
            ? volumeSearch.results
            : volumeSearch.results.filter { !isHiddenFileName($0.name) }
    }

    func availableSearchCategories(showingHidden: Bool) -> [FileCategory] {
        FileCategory.present(
            in: visibleSearchResults(showingHidden: showingHidden) + visibleVolumeResults(showingHidden: showingHidden)
        )
    }
}
