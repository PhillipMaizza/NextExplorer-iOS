import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import Foundation

@Reducer
public struct FavoriteSearchFeature {
    @ObservableState
    public struct State: Equatable {
        public var searchQuery = ""
        public var fileSearchResults: IdentifiedArrayOf<SearchResultItem>?
        public var searchPhase: DataPhase = .idle
        public var selectedSearchCategories: Set<FileCategory> = []
        public var searchOnDeviceIDs: Set<String> = []
        var favoritePaths: [String]
        let serverURL: URL
        let cacheScope: String
        @Shared(.inMemory(UserPreferences.sharedKey)) var preferences = UserPreferences()

        init(serverURL: URL, cacheScope: String, favoritePaths: [String]) {
            self.serverURL = serverURL
            self.cacheScope = cacheScope
            self.favoritePaths = favoritePaths
        }

        var visibleSearchResults: [SearchResultItem] {
            fileSearchResults?.filter { preferences.shouldShowHiddenFiles || !isHiddenFileName($0.name) } ?? []
        }

        var availableSearchCategories: [FileCategory] {
            FileCategory.present(in: visibleSearchResults)
        }
    }

    public enum Action: Equatable, Sendable {
        case searchQueryChanged(String)
        case favoritesChanged([String])
        case fileSearchResponse(Result<[SearchResultItem], FilesClientError>, term: String)
        case searchRetryButtonTapped
        case searchCategoryToggled(FileCategory)
        case searchFilterCleared
        case computeSearchOnDevice
        case searchOnDeviceComputed(Set<String>)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case failed(String)
        }
    }

    enum CancelID: Hashable { case search, searchOnDevice }

    enum Constants {
        static let searchLimit = 100
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.directoryCacheStore) var directoryCacheStore
    @Dependency(\.offlineFileStore) var offlineFileStore
    @Dependency(\.continuousClock) var clock

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce(reduceSearch)
    }

    func reduceSearch(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .searchQueryChanged(query):
            let isNewTerm = SearchTerm(query) != SearchTerm(state.searchQuery)
            state.searchQuery = query
            guard isNewTerm else { return .none }
            return search(&state)

        case let .fileSearchResponse(_, term) where term != SearchTerm(state.searchQuery).text:
            return state.searchPhase == .loading ? search(&state, isDebounced: false) : .none

        case let .fileSearchResponse(.success(results), _):
            state.fileSearchResults = IdentifiedArrayOf.firstWins(SearchTerm(state.searchQuery).ranked(results))
            state.searchPhase = .loaded
            state.selectedSearchCategories.formIntersection(state.availableSearchCategories)
            return .none

        case let .fileSearchResponse(.failure(error), _):
            guard state.fileSearchResults == nil else {
                state.searchPhase = .loaded
                return .send(.delegate(.failed(error.userMessage)))
            }
            state.searchPhase = .failure(error)
            return .none

        case .searchRetryButtonTapped:
            return search(&state, isDebounced: false)

        default:
            return reduceFilters(&state, action)
        }
    }

    func reduceFilters(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .searchCategoryToggled(category):
            state.selectedSearchCategories.formSymmetricDifference([category])
            return .none

        case .searchFilterCleared:
            state.selectedSearchCategories = []
            return .none

        case .computeSearchOnDevice:
            return .searchOnDevice(
                state.fileSearchResults?.elements ?? [],
                ids: &state.searchOnDeviceIDs,
                store: offlineFileStore.pinned(to: state.cacheScope),
                cancelID: CancelID.searchOnDevice
            ) { .searchOnDeviceComputed($0) }

        case let .searchOnDeviceComputed(ids):
            state.searchOnDeviceIDs = ids
            return .none

        case let .favoritesChanged(paths):
            state.favoritePaths = paths
            return .none

        case .delegate, .searchQueryChanged, .fileSearchResponse, .searchRetryButtonTapped:
            return .none
        }
    }

    func search(_ state: inout State, isDebounced: Bool = true) -> Effect<Action> {
        let term = SearchTerm(state.searchQuery)
        guard term.isSearchable else {
            state.fileSearchResults = nil
            state.selectedSearchCategories = []
            state.searchPhase = .idle
            return .cancel(id: CancelID.search)
        }
        guard !state.favoritePaths.isEmpty else {
            state.fileSearchResults = []
            state.searchPhase = .loaded
            return .cancel(id: CancelID.search)
        }
        state.searchPhase = .loading
        let search = FavoriteSearch(
            paths: state.favoritePaths,
            term: term,
            serverURL: state.serverURL,
            filesClient: filesClient,
            directoryCacheStore: directoryCacheStore.bound(to: state.cacheScope),
            offlineFileStore: offlineFileStore.pinned(to: state.cacheScope)
        )
        let clock = clock
        return .run { send in
            if isDebounced {
                try await clock.sleep(for: FilesClient.searchDebounce)
            }
            if let response = try await search.response() {
                await send(response)
            }
        }
        .cancellable(id: CancelID.search, cancelInFlight: true)
    }

    struct FavoriteSearch: Sendable {
        let paths: [String]
        let term: SearchTerm
        let serverURL: URL
        let filesClient: FilesClient
        let directoryCacheStore: DirectoryCacheStore
        let offlineFileStore: OfflineFileStore

        func response() async throws -> Action? {
            let query = term.text
            let outcomes = try await FavoriteSearchFeature.searchEveryFavorite(
                paths,
                serverURL: serverURL,
                query: query,
                filesClient: filesClient
            )
            let hits = outcomes.compactMap { try? $0.get() }.flatMap { $0 }
            let firstFailure = outcomes.compactMap { outcome -> FilesClientError? in
                if case let .failure(error) = outcome {
                    return error
                }
                return nil
            }.first
            if hits.isEmpty, firstFailure == .offline {
                return await keptResponse()
            }
            if hits.isEmpty, let firstFailure {
                return .fileSearchResponse(.failure(firstFailure), term: query)
            }
            return .fileSearchResponse(.success(hits), term: query)
        }

        private func keptResponse() async -> Action? {
            let term = term
            let paths = paths
            let serverURL = serverURL
            let directoryCacheStore = directoryCacheStore
            let offlineFileStore = offlineFileStore
            let read = Task.detached(priority: .userInitiated) {
                FavoriteSearchFeature.keptMatches(
                    under: paths,
                    term: term,
                    serverURL: serverURL,
                    directoryCacheStore: directoryCacheStore,
                    offlineFileStore: offlineFileStore
                )
            }
            let kept = await withTaskCancellationHandler { await read.value } onCancel: { read.cancel() }
            guard !Task.isCancelled else { return nil }
            return kept.matches.isEmpty && !kept.heldItems
                ? .fileSearchResponse(.failure(.offline), term: term.text)
                : .fileSearchResponse(.success(kept.matches), term: term.text)
        }
    }

    static func searchEveryFavorite(
        _ paths: [String],
        serverURL: URL,
        query: String,
        filesClient: FilesClient
    ) async throws -> [Result<[SearchResultItem], FilesClientError>] {
        try await withThrowingTaskGroup(of: Result<[SearchResultItem], FilesClientError>.self) { group in
            for path in paths {
                group.addTask {
                    try await apiResult {
                        try await filesClient.search(serverURL, path, query, Constants.searchLimit).items
                    }
                }
            }
            var outcomes: [Result<[SearchResultItem], FilesClientError>] = []
            for try await outcome in group {
                outcomes.append(outcome)
            }
            return outcomes
        }
    }

    static func keptMatches(
        under paths: [String],
        term: SearchTerm,
        serverURL: URL,
        directoryCacheStore: DirectoryCacheStore,
        offlineFileStore: OfflineFileStore
    ) -> (matches: [SearchResultItem], heldItems: Bool) {
        var heldItems = false
        let matches = paths.flatMap { path -> [SearchResultItem] in
            let items = BrowseFeature.savedAndKeptItems(
                under: path,
                serverURL: serverURL,
                directoryCacheStore: directoryCacheStore,
                offlineFileStore: offlineFileStore
            )
            heldItems = heldItems || !items.isEmpty
            return BrowseFeature.searchMatches(items, term: term, below: path)
        }
        return (matches, heldItems)
    }
}
