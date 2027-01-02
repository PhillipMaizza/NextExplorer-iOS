import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import FolderPickerFeature
import Foundation
import Localization
import NXTFoundation

/// The Mac search panel, as the web client's Spotlight: type to search below the folder on
/// screen, arrow keys move through the hits, Return opens the highlighted one. It owns only the
/// query and its answer; opening a hit is the parent's job, through the delegate.
@Reducer
public struct SpotlightFeature {
    @ObservableState
    public struct State: Equatable {
        var query = ""
        /// `.loading` covers the typing wait and the request, so a search that has not started yet
        /// never reads as "no matches".
        var phase: DataPhase = .idle
        var results: IdentifiedArrayOf<SearchResultItem> = []
        var onDeviceIDs: Set<String> = []
        /// `nil` until an arrow key or the pointer moves there, when Return opens the first.
        var highlight: Highlight?
        var limit = FilesClient.searchLimitSteps[0]
        var shortfall: SearchShortfall?
        let serverURL: URL
        /// The folder on screen in Browse, else the volume root: the search covers everything, and
        /// the hits inside this folder are listed first.
        let basePath: String
        /// Read for the Show Thumbnails setting, so image, video and audio hits show their picture.
        @Shared(.inMemory(UserPreferences.sharedKey)) var preferences = UserPreferences()

        enum Highlight: Equatable {
            case keyboard(Int)
            case pointer(Int)

            var index: Int {
                switch self {
                case let .keyboard(index), let .pointer(index): index
                }
            }
        }

        public init(serverURL: URL, basePath: String) {
            self.serverURL = serverURL
            self.basePath = basePath
        }

        var isTooShort: Bool {
            SearchTerm(query).isTooShort
        }

        mutating func clearResults() {
            results = []
            shortfall = nil
            highlight = nil
        }

        var canShowMore: Bool {
            shortfall.widerLimit(than: limit) != nil
        }

        var hasBody: Bool {
            !results.isEmpty || statusText != nil || canShowMore
        }

        /// What the panel says while there is nothing to list, or after the list.
        var statusText: String? {
            if isTooShort {
                return SearchHint.tooShort
            }
            switch phase {
            case .idle: return nil
            case .loading: return results.isEmpty ? L10n.Common.loading : nil
            case let .failed(message, _): return message
            case .loaded:
                if let shortfall {
                    return shortfall.message
                }
                return results.isEmpty ? L10n.Browse.searchNoMatchesInFolder(query) : nil
            }
        }

        var sections: SearchResultSections {
            SearchResultSections(Array(results), onDeviceIDs: onDeviceIDs)
        }

        var displayed: [SearchResultItem] {
            sections.onDevice + sections.remote
        }

        /// The hit Return opens: the highlighted one, else the first once it answers the typed term.
        var returnTarget: SearchResultItem? {
            returnIndex.flatMap { displayed[safe: $0] }
        }

        var returnIndex: Int? {
            highlight?.index ?? (isShowingEarlierAnswer ? nil : 0)
        }

        var keyboardTarget: SearchResultItem? {
            guard case let .keyboard(index) = highlight else { return nil }
            return displayed[safe: index]
        }

        private var isShowingEarlierAnswer: Bool {
            let isShowingMore = limit > FilesClient.searchLimitSteps[0]
            return phase == .loading && !isShowingMore
        }
    }

    public enum Action: Equatable, Sendable {
        case queryChanged(String)
        case searchResponse(Result<SearchPage, FilesClientError>, term: String)
        case savedMatchesLoaded([SearchResultItem])
        case onDeviceComputed(Set<String>)
        case showMoreButtonTapped
        case selectionMoved(Direction)
        case highlighted(Int?)
        case submitted
        case resultButtonTapped(SearchResultItem)
        case closeRequested
        case delegate(Delegate)

        public enum Direction: Equatable, Sendable {
            case up, down
        }

        public enum Delegate: Equatable, Sendable {
            case openResult(SearchResultItem)
            case closed
        }
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.continuousClock) var clock
    @Dependency(\.directoryCacheStore) var directoryCacheStore
    @Dependency(\.offlineFileStore) var offlineFileStore
    @Dependency(\.cacheScope) var cacheScope

    private enum CancelID { case search, onDevice }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .queryChanged(query):
                // Return re sends the field's unchanged text: it must keep the highlight Return opens.
                guard query != state.query else { return .none }
                let isNewTerm = SearchTerm(query) != SearchTerm(state.query)
                state.query = query
                guard isNewTerm || state.phase.errorMessage != nil else { return .none }
                state.highlight = nil
                if isNewTerm {
                    state.limit = FilesClient.searchLimitSteps[0]
                }
                guard SearchTerm(query).isSearchable else {
                    state.clearResults()
                    state.onDeviceIDs = []
                    state.phase = .idle
                    return .cancel(id: CancelID.search)
                }
                state.phase = .loading
                return search(state, isDebounced: true)

            case let .searchResponse(_, term) where term != SearchTerm(state.query).text:
                return state.phase == .loading ? search(state, isDebounced: false) : .none

            case let .searchResponse(.success(page), _):
                state.results = IdentifiedArrayOf.firstWins(page.items)
                state.shortfall = SearchShortfall(page)
                state.highlight = nil
                state.phase = .loaded
                return findOnDevice(&state)

            case .searchResponse(.failure(.offline), _):
                // Without a connection what is kept on the device is still found, never invented.
                state.clearResults()
                return savedMatches(state)

            case let .savedMatchesLoaded(matches):
                state.results = IdentifiedArrayOf.firstWins(matches)
                state.highlight = nil
                state.phase = .loaded
                return findOnDevice(&state)

            case let .onDeviceComputed(ids):
                state.onDeviceIDs = ids
                return .none

            case let .searchResponse(.failure(error), _):
                state.clearResults()
                state.onDeviceIDs = []
                state.phase = .failed(searchFailureMessage(error))
                return .none

            case .showMoreButtonTapped:
                guard let limit = state.shortfall.widerLimit(than: state.limit) else { return .none }
                state.limit = limit
                state.phase = .loading
                return search(state, isDebounced: false)

            case let .selectionMoved(direction):
                let count = state.displayed.count
                guard count > 0 else { return .none }
                switch direction {
                case .down: state.highlight = .keyboard(((state.highlight?.index ?? 0) + 1) % count)
                case .up: state.highlight = .keyboard(((state.highlight?.index ?? 0) - 1 + count) % count)
                }
                return .none

            case let .highlighted(index):
                state.highlight = index.map { .pointer($0) }
                return .none

            case .submitted where state.phase.errorMessage != nil && SearchTerm(state.query).isSearchable:
                state.phase = .loading
                return search(state, isDebounced: false)

            case .submitted:
                guard let target = state.returnTarget else { return .none }
                return .send(.delegate(.openResult(target)))

            case let .resultButtonTapped(result):
                return .send(.delegate(.openResult(result)))

            case .closeRequested:
                return .merge(.cancel(id: CancelID.search), .send(.delegate(.closed)))

            case .delegate:
                return .none
            }
        }
    }

    private func findOnDevice(_ state: inout State) -> Effect<Action> {
        .searchOnDevice(
            Array(state.results),
            ids: &state.onDeviceIDs,
            store: offlineFileStore.pinned(to: cacheScope.current()),
            cancelID: CancelID.onDevice
        ) { .onDeviceComputed($0) }
    }

    /// What the device holds that the term matches, the folder on screen's first.
    private func savedMatches(_ state: State) -> Effect<Action> {
        let scope = cacheScope.current()
        let directoryCache = directoryCacheStore.bound(to: scope)
        let offline = offlineFileStore.pinned(to: scope)
        let serverURL = state.serverURL
        let base = state.basePath
        let term = SearchTerm(state.query)
        return .run { send in
            let matches = await Task.detached(priority: .userInitiated) {
                let items = SavedSearch.savedAndKeptItems(
                    under: "",
                    serverURL: serverURL,
                    directoryCacheStore: directoryCache,
                    offlineFileStore: offline
                )
                let matches = term.ranked(SavedSearch.searchMatches(items, term: term, below: ""))
                return SpotlightFeature.folderFirst(matches, below: base)
            }.valueForwardingCancellation
            guard !Task.isCancelled else { return }
            await send(.savedMatchesLoaded(matches))
        }
        .cancellable(id: CancelID.search, cancelInFlight: true)
    }

    /// The hits inside `base` (its whole subtree) first, each group keeping its order.
    static func folderFirst(_ hits: [SearchResultItem], below base: String) -> [SearchResultItem] {
        guard !base.isEmpty else { return hits }
        let isInside = { (hit: SearchResultItem) in hit.path == base || hit.path.hasPrefix(base + "/") }
        return hits.filter(isInside) + hits.filter { !isInside($0) }
    }

    private func search(_ state: State, isDebounced: Bool) -> Effect<Action> {
        let filesClient = filesClient
        let clock = clock
        let serverURL = state.serverURL
        let basePath = state.basePath
        let term = SearchTerm(state.query).text
        let limit = state.limit
        return .api(
            cancelID: CancelID.search,
            operation: {
                if isDebounced {
                    try await clock.sleep(for: FilesClient.searchDebounce)
                }
                guard !basePath.isEmpty else {
                    return try await filesClient.search(serverURL, "", term, limit)
                }
                // The folder gets its own search: the volume wide page can fill up before reaching
                // its hits. Listed first, they win the duplicates the wider search repeats.
                async let inFolder = filesClient.search(serverURL, basePath, term, limit)
                async let everywhere = filesClient.search(serverURL, "", term, limit)
                // The wider answer decides: a folder that cannot be searched only loses its head start.
                let everywherePage = try await everywhere
                let folderItems = await (try? inFolder)?.items ?? []
                var page = everywherePage
                page.items = folderItems + everywherePage.items
                return page
            },
            response: { .searchResponse($0, term: term) }
        )
    }
}
