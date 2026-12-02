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
    private enum Constants {
        static let term = "internet"
        static let earlierTerm = "inter"
        static let bills = "Bills"
        static let internetPDF = "internet.pdf"
        static let photosInternet = "photos-internet.png"
        static let billsID = "1"
        static let photosID = "2"
        static let termWithSpace = "internet "
        static let shortTerm = "B"
        static let unmatchedShortTerm = "z"
    }

    private let hit = SearchResultItem(
        name: Constants.internetPDF,
        path: Constants.bills,
        kind: SearchResultItem.fileKind
    )

    /// One favorite, `Bills`, whose search records each term it was asked and answers `hit`.
    private func searchingStore(
        _ state: FavoritesFeature.State? = nil,
        clock: TestClock<Duration>,
        queries: LockIsolated<[String]>
    ) -> TestStoreOf<FavoritesFeature> {
        var initial = state ?? FavoritesFeature.State(serverURL: serverURL)
        initial.favorites = [makeFavorite(id: Constants.billsID, path: Constants.bills)]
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
        state.fileSearchResults = [hit, dotFile]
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
        state.searchQuery = Constants.term
        state.fileSearchResults = [hit, photo]
        state.searchPhase = .loaded
        #expect(state.availableSearchCategories == [.image, .document])
        #expect(state.searchCategoryCounts == [.image: 1, .document: 1])
        let store = TestStore(initialState: state) { FavoritesFeature() }

        await store.send(.searchCategoryToggled(.image)) {
            $0.selectedSearchCategories = [.image]
        }
        #expect(store.state.displayedSearchResults == [photo])

        await store.send(.fileSearchResponse(.success([hit]), term: Constants.term)) {
            $0.fileSearchResults = [hit]
            $0.selectedSearchCategories = []
        }
        #expect(store.state.displayedSearchResults == [hit])
    }

    @Test
    func searchQueryChangedFiltersDisplayedFavorites() async {
        let vacation = makeFavorite(id: "1", path: "Photos/Vacation")
        let work = makeFavorite(id: "2", path: TestPath.documentsWork)
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [vacation, work]

        let clock = TestClock()
        let store = TestStore(initialState: state) {
            FavoritesFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.filesClient.search = { _, _, _, _ in [] }
        }

        // The name filter over the favorite folders still applies (a query also kicks off the
        // recursive file search fan out, exercised in its own test).
        await store.send(.searchQueryChanged("vaca")) {
            $0.searchQuery = "vaca"
            $0.searchPhase = .loading
        }
        #expect(store.state.displayedFavorites == [vacation])

        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.fileSearchResponse) {
            $0.fileSearchResults = []
            $0.searchPhase = .loaded
        }
    }

    @Test
    func rootSearchFansOutAcrossEveryFavoriteAndMergesResults() async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [
            makeFavorite(id: Constants.billsID, path: Constants.bills),
            makeFavorite(id: Constants.photosID, path: TestFolder.photos),
        ]

        let billsHit = hit
        let photosHit = SearchResultItem(
            name: Constants.photosInternet,
            path: TestFolder.photos,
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
                case TestFolder.photos: return [photosHit]
                default: return []
                }
            }
        }

        await store.send(.searchQueryChanged("internet")) {
            $0.searchQuery = "internet"
            $0.searchPhase = .loading
        }
        await clock.advance(by: FilesClient.searchDebounce)
        // Both hits merged into the results, alphabetically.
        await store.receive(\.fileSearchResponse) {
            $0.fileSearchResults = [billsHit, photosHit]
            $0.searchPhase = .loaded
        }

        // One backend search per favorite.
        #expect(searchedPaths.value == [Constants.bills, TestFolder.photos])
    }

    @Test
    func clearingTheQueryCancelsTheSearchAndClearsResults() async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [makeFavorite(id: Constants.billsID, path: Constants.bills)]
        state.searchQuery = "internet"
        state.fileSearchResults = [hit]
        state.searchPhase = .loaded
        let clock = TestClock()

        let store = TestStore(initialState: state) {
            FavoritesFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.filesClient.search = { _, _, _, _ in [] }
        }

        await store.send(.searchQueryChanged("")) {
            $0.searchQuery = ""
            $0.fileSearchResults = nil
            $0.searchPhase = .idle
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.finish()
    }

    @Test("Typing waits 350 ms before searching the favorites, and not a moment less")
    func typingWaitsOutTheDebounceExactly() async {
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = searchingStore(clock: clock, queries: queries)

        await store.send(.searchQueryChanged(Constants.term)) {
            $0.searchQuery = Constants.term
            $0.searchPhase = .loading
        }
        await clock.advance(by: TestSearchTiming.justBeforeDebounce)
        #expect(queries.value.isEmpty)

        await clock.advance(by: TestSearchTiming.lastMoment)
        await store.receive(\.fileSearchResponse) {
            $0.fileSearchResults = [hit]
            $0.searchPhase = .loaded
        }
        #expect(queries.value == [Constants.term])
    }

    @Test("An earlier term's answer landing late is dropped and the typed term is asked at once")
    func anEarlierTermsLateAnswerIsDroppedAndTheTypedTermAskedAgain() async {
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = searchingStore(clock: clock, queries: queries)

        await store.send(.searchQueryChanged(Constants.term)) {
            $0.searchQuery = Constants.term
            $0.searchPhase = .loading
        }
        await store.send(.fileSearchResponse(.success([]), term: Constants.earlierTerm))
        await store.receive(\.fileSearchResponse) {
            $0.fileSearchResults = [hit]
            $0.searchPhase = .loaded
        }
        #expect(queries.value == [Constants.term], "asked without waiting out the debounce")
    }

    @Test("A typed space leaves the server's term unchanged, so the pending search keeps its wait")
    func aTypedSpaceKeepsThePendingSearch() async {
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = searchingStore(clock: clock, queries: queries)

        await store.send(.searchQueryChanged(Constants.term)) {
            $0.searchQuery = Constants.term
            $0.searchPhase = .loading
        }
        await clock.advance(by: TestSearchTiming.partOfDebounce)
        await store.send(.searchQueryChanged(Constants.termWithSpace)) {
            $0.searchQuery = Constants.termWithSpace
        }
        await clock.advance(by: TestSearchTiming.restOfDebounce)
        await store.receive(\.fileSearchResponse) {
            $0.fileSearchResults = [hit]
            $0.searchPhase = .loaded
        }
        #expect(queries.value == [Constants.term])
    }

    @Test("Retry searches at once, without the typing wait")
    func retrySearchesAtOnce() async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.searchQuery = Constants.term
        state.searchPhase = .failed(FilesClientError.offline.userMessage)
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = searchingStore(state, clock: clock, queries: queries)

        await store.send(.searchRetryTapped) {
            $0.searchPhase = .loading
        }
        await store.receive(\.fileSearchResponse) {
            $0.fileSearchResults = [hit]
            $0.searchPhase = .loaded
        }
        #expect(queries.value == [Constants.term])
    }

    /// A store whose search waits on `gate`, records each term and answers `hit`; the favorites
    /// fetch answers `Bills`.
    private func heldSearchStore(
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

    @Test("A term typed before the favorites loaded searches them as soon as they land")
    func aTermTypedBeforeTheListLoadedSearchesItWhenItLands() async {
        let bills = makeFavorite(id: Constants.billsID, path: Constants.bills)
        let gate = AsyncGate()
        let queries = LockIsolated<[String]>([])
        let store = heldSearchStore(FavoritesFeature.State(serverURL: serverURL), gate: gate, queries: queries)

        // No favorites yet: nothing to search, so nothing is asked.
        await store.send(.searchQueryChanged(Constants.term)) {
            $0.searchQuery = Constants.term
            $0.fileSearchResults = []
            $0.searchPhase = .loaded
        }
        await store.send(.favoritesResponse(.success([bills]))) {
            $0.phase = .loaded
            $0.favorites = [bills]
            $0.searchPhase = .loading
        }
        #expect(store.state.isSearchPending)
        await store.receive(\.offlineAvailabilityComputed)
        gate.open()
        await store.receive(\.fileSearchResponse) {
            $0.fileSearchResults = [hit]
            $0.searchPhase = .loaded
        }
        #expect(!store.state.isSearchPending)
        #expect(queries.value == [Constants.term])
    }

    @Test("The same favorites fetched again leave the results alone and ask nothing")
    func theSameFavoritesAgainLeaveTheResultsAlone() async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [makeFavorite(id: Constants.billsID, path: Constants.bills)]
        state.phase = .loaded
        state.searchQuery = Constants.term
        state.fileSearchResults = [hit]
        state.searchPhase = .loaded
        let queries = LockIsolated<[String]>([])
        let store = heldSearchStore(state, gate: AsyncGate(), queries: queries)

        await store.send(.favoritesResponse(.success([makeFavorite(id: Constants.billsID, path: Constants.bills)])))
        await store.receive(\.offlineAvailabilityComputed)
        #expect(queries.value.isEmpty)
    }

    @Test("Refreshing while searching searches again at once and keeps the results on screen meanwhile")
    func refreshingWhileSearchingSearchesAgain() async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [makeFavorite(id: Constants.billsID, path: Constants.bills)]
        state.phase = .loaded
        state.searchQuery = Constants.term
        state.fileSearchResults = []
        state.searchPhase = .loaded
        let gate = AsyncGate()
        let queries = LockIsolated<[String]>([])
        let store = heldSearchStore(state, gate: gate, queries: queries)

        await store.send(.refreshButtonTapped) {
            $0.phase = .loading
            $0.searchPhase = .loading
        }
        // The rows already on screen stay, and the header says a newer answer is coming.
        #expect(store.state.fileSearchResults == [])
        #expect(store.state.isSearchPending)
        await store.receive(\.favoritesResponse.success) {
            $0.phase = .loaded
        }
        await store.receive(\.offlineAvailabilityComputed)
        gate.open()
        await store.receive(\.fileSearchResponse) {
            $0.fileSearchResults = [hit]
            $0.searchPhase = .loaded
        }
        #expect(!store.state.isSearchPending)
        #expect(queries.value == [Constants.term])
    }

    @Test("A term too short to search filters the favorites by name, asks nothing and shows no skeleton")
    func aShortTermFiltersTheFavoritesByName() async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [
            makeFavorite(id: Constants.billsID, path: Constants.bills),
            makeFavorite(id: Constants.photosID, path: TestFolder.photos),
        ]
        state.phase = .loaded
        let queries = LockIsolated<[String]>([])
        let store = heldSearchStore(state, gate: AsyncGate(), queries: queries)

        await store.send(.searchQueryChanged(Constants.shortTerm)) {
            $0.searchQuery = Constants.shortTerm
        }

        #expect(!store.state.isSearching)
        #expect(store.state.isSearchTermTooShort)
        #expect(store.state.displayedFavorites.map(\.path) == [Constants.bills])
        #expect(!store.state.hasNoMatchingFavorites)
        #expect(queries.value.isEmpty)
    }

    @Test("A short term no favorite holds says so instead of showing an empty list")
    func aShortTermMatchingNothingSaysSo() {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [makeFavorite(id: Constants.billsID, path: Constants.bills)]
        state.searchQuery = Constants.unmatchedShortTerm

        #expect(state.hasNoMatchingFavorites)
        state.searchQuery = Constants.term
        #expect(!state.hasNoMatchingFavorites)
        #expect(state.isSearching)
    }

    @Test("Show in Enclosing Folder pushes the folder that holds the result and keeps the search under it")
    func showInEnclosingFolderPushesTheFolderAndKeepsTheSearch() async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [makeFavorite(id: Constants.billsID, path: Constants.bills)]
        state.searchQuery = Constants.term
        state.fileSearchResults = [hit]
        state.searchPhase = .loaded
        let store = TestStore(initialState: state) {
            FavoritesFeature()
        }

        var folder = BrowseFeature.State(serverURL: serverURL, directoryPath: Constants.bills, title: Constants.bills)
        folder.reveal = .select(hit.id)
        await store.send(.searchResultEnclosingFolderTapped(hit)) {
            $0.path.append(folder)
        }
        #expect(store.state.searchQuery == Constants.term)
        #expect(store.state.fileSearchResults == [hit])
    }

    @Test("The favorites' answers merge in the server's order, closest name first and contents last")
    func mergedAnswersFollowTheServersOrder() async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [
            makeFavorite(id: Constants.billsID, path: Constants.bills),
            makeFavorite(id: Constants.photosID, path: TestFolder.photos),
        ]
        state.searchQuery = Constants.term
        let contains = SearchResultItem(
            name: Constants.photosInternet,
            path: TestFolder.photos,
            kind: SearchResultItem.fileKind,
            isNameMatch: true
        )
        let content = SearchResultItem(
            name: "readme.txt",
            path: Constants.bills,
            kind: SearchResultItem.fileKind,
            matchLine: Constants.term,
            matchLineNumber: 1,
            isNameMatch: false,
            isContentMatch: true
        )
        let store = TestStore(initialState: state) {
            FavoritesFeature()
        }

        await store.send(.fileSearchResponse(.success([content, contains, hit]), term: Constants.term)) {
            $0.fileSearchResults = [hit, contains, content]
            $0.searchPhase = .loaded
        }
    }
}
