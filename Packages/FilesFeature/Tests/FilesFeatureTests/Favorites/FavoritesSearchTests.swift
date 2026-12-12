import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct FavoritesSearchTests: FavoritesTestSupport {
    enum Constants {
        static let term = "internet"
        static let earlierTerm = "inter"
        static let bills = TestFolder.bills
        static let internetPDF = "internet.pdf"
        static let photosInternet = "photos-internet.png"
        static let billsID = "1"
        static let photosID = "2"
        static let termWithSpace = "internet "
        static let shortTerm = "B"
        static let unmatchedShortTerm = "z"
    }

    let hit = SearchResultItem(
        name: Constants.internetPDF,
        path: Constants.bills,
        kind: SearchResultItem.fileKind
    )

    /// One favorite, `Bills`, whose search records each term it was asked and answers `hit`.
    func searchingStore(
        _ state: FavoritesFeature.State? = nil,
        clock: TestClock<Duration>,
        queries: LockIsolated<[String]>
    ) -> TestStoreOf<FavoritesFeature> {
        var initial = state ?? FavoritesFeature.State(serverURL: serverURL)
        initial.favorites = [makeFavorite(id: Constants.billsID, path: Constants.bills)]
        initial.syncSearchPaths()
        let hit = hit
        return TestStore(initialState: initial) {
            FavoritesFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.filesClient.search = { _, _, query, _ in
                queries.withValue { $0.append(query) }
                return [hit]
            }
        }
    }

    @Test("A hidden file shows in the results only while Show Hidden Files is on", arguments: [false, true])
    func hiddenResultsFollowThePreference(showsHidden: Bool) {
        let dotFile = SearchResultItem(name: TestFile.dotFile, path: Constants.bills, kind: SearchResultItem.fileKind)
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.$preferences.withLock { $0.shouldShowHiddenFiles = showsHidden }
        state.search.fileSearchResults = [hit, dotFile]
        #expect(state.displayedSearchResults.map(\.name) == (showsHidden
                ? [Constants.internetPDF, TestFile.dotFile]
                : [Constants.internetPDF]))
    }

    @Test("The Kind filter counts each kind, narrows the results and drops a kind the next answer no longer has")
    func kindFilterNarrowsResults() async {
        let hit = hit
        let photo = SearchResultItem(
            name: Constants.photosInternet,
            path: Constants.bills,
            kind: SearchResultItem.fileKind
        )
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.search.searchQuery = Constants.term
        state.search.fileSearchResults = [hit, photo]
        state.search.searchPhase = .loaded
        #expect(state.availableSearchCategories == [.image, .document])
        #expect(state.searchCategoryCounts == [.image: 1, .document: 1])
        let store = TestStore(initialState: state) { FavoritesFeature() }

        await store.send(.search(.searchCategoryToggled(.image))) {
            $0.search.selectedSearchCategories = [.image]
        }
        #expect(store.state.displayedSearchResults == [photo])

        await store.send(.search(.fileSearchResponse(.success([hit]), term: Constants.term))) {
            $0.search.fileSearchResults = [hit]
            $0.search.selectedSearchCategories = []
        }
        #expect(store.state.displayedSearchResults == [hit])
    }

    @Test
    func searchQueryChangedFiltersDisplayedFavorites() async {
        let vacation = makeFavorite(id: "1", path: TestPath.photosVacation)
        let work = makeFavorite(id: "2", path: TestPath.documentsWork)
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [vacation, work]
        state.syncSearchPaths()

        let clock = TestClock()
        let store = TestStore(initialState: state) {
            FavoritesFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.filesClient.search = { _, _, _, _ in [] }
        }

        // The name filter over the favorite folders still applies (a query also kicks off the
        // recursive file search fan out, exercised in its own test).
        await store.send(.search(.searchQueryChanged("vaca"))) {
            $0.search.searchQuery = "vaca"
            $0.search.searchPhase = .loading
        }
        #expect(store.state.displayedFavorites == [vacation])

        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.fileSearchResponse) {
            $0.search.fileSearchResults = []
            $0.search.searchPhase = .loaded
        }
    }

    @Test
    func removingFavoritesWhileSearchingSearchesAgainWithTheOnesLeft() async {
        let vacation = makeFavorite(id: "1", path: TestPath.photosVacation)
        let work = makeFavorite(id: "2", path: TestPath.documentsWork)
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [vacation, work]
        state.syncSearchPaths()
        state.search.searchQuery = "vaca"
        state.search.fileSearchResults = [hit]
        state.search.searchPhase = .loaded
        let store = TestStore(initialState: state) {
            FavoritesFeature()
        } withDependencies: {
            $0.filesClient.search = { _, _, _, _ in [] }
        }

        await store.send(.bulkRemoveResponse(removedPaths: [vacation.path], attempted: 1)) {
            $0.favorites = [work]
            $0.isSelecting = false
        }
        await receiveSearchPaths(store, [work])
        await store.receive(\.search.searchRetryButtonTapped) { $0.search.searchPhase = .loading }
        await store.receive(\.search.fileSearchResponse) {
            $0.search.fileSearchResults = []
            $0.search.searchPhase = .loaded
        }
    }

    @Test
    func rootSearchFansOutAcrossEveryFavoriteAndMergesResults() async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [
            makeFavorite(id: Constants.billsID, path: Constants.bills),
            makeFavorite(id: Constants.photosID, path: SampleName.photos),
        ]
        state.syncSearchPaths()

        let billsHit = hit
        let photosHit = SearchResultItem(
            name: Constants.photosInternet,
            path: SampleName.photos,
            kind: SearchResultItem.fileKind
        )
        let clock = TestClock()
        let searchedPaths = LockIsolated<Set<String>>([])

        let store = TestStore(initialState: state) {
            FavoritesFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.filesClient.search = { _, path, _, _ in
                searchedPaths.withValue { _ = $0.insert(path) }
                switch path {
                case Constants.bills: return [billsHit]
                case SampleName.photos: return [photosHit]
                default: return []
                }
            }
        }

        await store.send(.search(.searchQueryChanged("internet"))) {
            $0.search.searchQuery = "internet"
            $0.search.searchPhase = .loading
        }
        await clock.advance(by: FilesClient.searchDebounce)
        // Both hits merged into the results, alphabetically.
        await store.receive(\.search.fileSearchResponse) {
            $0.search.fileSearchResults = [billsHit, photosHit]
            $0.search.searchPhase = .loaded
        }

        #expect(searchedPaths.value == [Constants.bills, SampleName.photos])
    }

    @Test
    func clearingTheQueryCancelsTheSearchAndClearsResults() async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [makeFavorite(id: Constants.billsID, path: Constants.bills)]
        state.syncSearchPaths()
        state.search.searchQuery = "internet"
        state.search.fileSearchResults = [hit]
        state.search.searchPhase = .loaded
        let clock = TestClock()

        let store = TestStore(initialState: state) {
            FavoritesFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.filesClient.search = { _, _, _, _ in [] }
        }

        await store.send(.search(.searchQueryChanged(""))) {
            $0.search.searchQuery = ""
            $0.search.fileSearchResults = nil
            $0.search.searchPhase = .idle
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.finish()
    }

    @Test("Typing waits 350 ms before searching the favorites, and not a moment less")
    func typingWaitsOutTheDebounceExactly() async {
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = searchingStore(clock: clock, queries: queries)

        await store.send(.search(.searchQueryChanged(Constants.term))) {
            $0.search.searchQuery = Constants.term
            $0.search.searchPhase = .loading
        }
        await clock.advance(by: TestSearchTiming.justBeforeDebounce)
        #expect(queries.value.isEmpty)

        await clock.advance(by: TestSearchTiming.lastMoment)
        await store.receive(\.search.fileSearchResponse) {
            $0.search.fileSearchResults = [hit]
            $0.search.searchPhase = .loaded
        }
        #expect(queries.value == [Constants.term])
    }

    @Test("An earlier term's answer landing late is dropped and the typed term is asked at once")
    func anEarlierTermsLateAnswerIsDroppedAndTheTypedTermAskedAgain() async {
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = searchingStore(clock: clock, queries: queries)

        await store.send(.search(.searchQueryChanged(Constants.term))) {
            $0.search.searchQuery = Constants.term
            $0.search.searchPhase = .loading
        }
        await store.send(.search(.fileSearchResponse(.success([]), term: Constants.earlierTerm)))
        await store.receive(\.search.fileSearchResponse) {
            $0.search.fileSearchResults = [hit]
            $0.search.searchPhase = .loaded
        }
        #expect(queries.value == [Constants.term], "asked without waiting out the debounce")
    }

    @Test("A typed space leaves the server's term unchanged, so the pending search keeps its wait")
    func aTypedSpaceKeepsThePendingSearch() async {
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = searchingStore(clock: clock, queries: queries)

        await store.send(.search(.searchQueryChanged(Constants.term))) {
            $0.search.searchQuery = Constants.term
            $0.search.searchPhase = .loading
        }
        await clock.advance(by: TestSearchTiming.partOfDebounce)
        await store.send(.search(.searchQueryChanged(Constants.termWithSpace))) {
            $0.search.searchQuery = Constants.termWithSpace
        }
        await clock.advance(by: TestSearchTiming.restOfDebounce)
        await store.receive(\.search.fileSearchResponse) {
            $0.search.fileSearchResults = [hit]
            $0.search.searchPhase = .loaded
        }
        #expect(queries.value == [Constants.term])
    }

    @Test("Retry searches at once, without the typing wait")
    func retrySearchesAtOnce() async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.search.searchQuery = Constants.term
        state.search.searchPhase = .failed(FilesClientError.offline.userMessage)
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = searchingStore(state, clock: clock, queries: queries)

        await store.send(.search(.searchRetryButtonTapped)) {
            $0.search.searchPhase = .loading
        }
        await store.receive(\.search.fileSearchResponse) {
            $0.search.fileSearchResults = [hit]
            $0.search.searchPhase = .loaded
        }
        #expect(queries.value == [Constants.term])
    }

    @Test("A search that fails over results already shown keeps them and shows the error")
    func failureOverShownResultsShowsTheError() async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.search.searchQuery = Constants.term
        state.search.fileSearchResults = [hit]
        state.search.searchPhase = .loading
        let store = TestStore(initialState: state) {
            FavoritesFeature()
        }

        await store.send(.search(.fileSearchResponse(.failure(.rateLimited), term: Constants.term))) {
            $0.search.searchPhase = .loaded
        }
        await store.receive(.search(.delegate(.failed(FilesClientError.rateLimited.userMessage)))) {
            $0.actionErrorMessage = FilesClientError.rateLimited.userMessage
        }
    }

    /// A store whose search waits on `gate`, records each term and answers `hit`; the favorites
    /// fetch answers `Bills`.
    func heldSearchStore(
        _ state: FavoritesFeature.State,
        gate: AsyncGate,
        queries: LockIsolated<[String]>
    ) -> TestStoreOf<FavoritesFeature> {
        let hit = hit
        let bills = makeFavorite(id: Constants.billsID, path: Constants.bills)
        return TestStore(initialState: state) {
            FavoritesFeature()
        } withDependencies: {
            $0.continuousClock = TestClock()
            $0.filesClient.favorites = { _ in [bills] }
            $0.filesClient.search = { _, _, query, _ in
                queries.withValue { $0.append(query) }
                try await gate.wait()
                return [hit]
            }
        }
    }
}
