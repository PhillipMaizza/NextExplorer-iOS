import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

/// A listing of the folder on screen landing during a search (live after the saved copy, a
/// refresh, a failure) only feeds the instant matches of a term too short to search; it never
/// restarts the server search. An explicit refresh while searching refreshes the results at once.
@Suite(.isolatedDependencies)
@MainActor
struct BrowseSearchRefreshTests {
    private enum Constants {
        static let refreshedName = "vacation-3.jpg"
    }

    private let photo = BrowseFixtures.file(SampleName.vacationJPG, in: SampleName.photos)
    private let deepHit = BrowseFixtures.deepSearchHit

    private var photoMatch: SearchResultItem {
        SearchResultItem(name: SampleName.vacationJPG, path: SampleName.photos, kind: SearchResultItem.fileKind)
    }

    private func listed(_ items: [FileItem]) -> BrowseResult {
        BrowseResult(items: items, access: BrowseTestSupport.readOnlyAccess, path: SampleName.photos)
    }

    private func loadedState() -> BrowseFeature.State {
        var state = BrowseFixtures.state(SampleName.photos, title: SampleName.photos)
        state.phase = .loaded
        return state
    }

    /// A store whose server search records each term it was asked and answers `deepHit`.
    private func searchingStore(
        _ state: BrowseFeature.State,
        clock: TestClock<Duration>,
        queries: LockIsolated<[String]>
    ) -> TestStoreOf<BrowseFeature> {
        let deepHit = deepHit
        return BrowseFixtures.store(state) {
            $0.continuousClock = clock
            $0.filesClient.search = { _, _, query, _ in
                queries.withValue { $0.append(query) }
                return [deepHit]
            }
        }
    }

    private func receiveListingSettled(_ store: TestStoreOf<BrowseFeature>) async {
        await store.receive(\.offline.availabilityRequested)
        await store.receive(.delegate(.listingAnswered(.ok)))
        await store.receive(\.offline.offlineAvailabilityComputed)
    }

    @Test("A listing that lands while the server search waits refreshes the instant matches and leaves the wait alone")
    func aListingDuringThePendingSearchLeavesItAlone() async {
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = searchingStore(loadedState(), clock: clock, queries: queries)

        await store.send(.search(.searchQueryChanged(TestSearch.term))) {
            $0.search.searchQuery = TestSearch.term
        }
        await store.receiveSearchStart {
            $0.search.searchResults = []
            $0.search.searchPhase = .loading
        }
        await clock.advance(by: TestSearchTiming.partOfDebounce)
        await store.send(.itemsResponse(.success(listed([photo])))) {
            $0.items = [photo]
            $0.access = BrowseTestSupport.readOnlyAccess
        }
        await store.receive(\.search.listingChanged) {
            $0.search.inputs = $0.searchInputs
            $0.search.searchResults = [photoMatch]
        }
        await receiveListingSettled(store)
        await clock.advance(by: TestSearchTiming.restOfDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchAnsweredTerm = TestSearch.term
            $0.search.searchPhase = .loaded
            $0.search.searchResults = [deepHit]
        }
        #expect(queries.value == [TestSearch.term])
    }

    @Test("A listing that lands after the server answered keeps its results and asks nothing")
    func aListingAfterTheAnswerKeepsTheResults() async {
        var state = loadedState()
        state.search.searchQuery = TestSearch.term
        state.search.searchResults = [deepHit]
        state.search.searchAnsweredTerm = TestSearch.term
        state.search.searchPhase = .loaded
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = searchingStore(state, clock: clock, queries: queries)

        await store.send(.itemsResponse(.success(listed([photo])))) {
            $0.items = [photo]
            $0.access = BrowseTestSupport.readOnlyAccess
        }
        await receiveListingSettled(store)
        await clock.advance(by: FilesClient.searchDebounce)
        await store.finish()
        #expect(queries.value.isEmpty)
    }

    @Test("A term too short for the server shows the new listing's matches as soon as it lands")
    func aShortTermFollowsTheNewListing() async {
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = searchingStore(loadedState(), clock: clock, queries: queries)

        await store.send(.search(.searchQueryChanged(TestSearch.shortTerm))) {
            $0.search.searchQuery = TestSearch.shortTerm
        }
        await store.receiveSearchStart {
            $0.search.searchResults = []
        }
        await store.receive(\.search.searchSavedItemsLoaded) {
            $0.search.searchSavedItems = [:]
        }
        await store.send(.itemsResponse(.success(listed([photo])))) {
            $0.items = [photo]
            $0.access = BrowseTestSupport.readOnlyAccess
        }
        await store.receive(\.search.listingChanged) {
            $0.search.inputs = $0.searchInputs
            $0.search.searchResults = [photoMatch]
        }
        await receiveListingSettled(store)
        #expect(queries.value.isEmpty)
    }

    @Test("A term too short for the server shows the saved copy's matches as soon as it paints")
    func aShortTermFollowsTheSavedCopy() async {
        var state = BrowseFixtures.state(SampleName.photos, title: SampleName.photos)
        state.phase = .loading
        state.search.searchQuery = TestSearch.shortTerm
        state.search.searchResults = []
        let store = BrowseFixtures.store(state)

        await store.send(.cachedListingPainted(CachedDirectory(
            path: SampleName.photos,
            items: [photo],
            access: BrowseTestSupport.readOnlyAccess,
            fetchedAt: MockDate.date
        ))) {
            $0.items = [photo]
            $0.access = BrowseTestSupport.readOnlyAccess
            $0.isShowingCachePaint = true
        }
        await store.receive(\.search.listingChanged) {
            $0.search.inputs = $0.searchInputs
            $0.search.searchResults = [photoMatch]
        }
    }

    @Test("A failure that clears an unconfirmed saved copy clears its matches for a short term too")
    func aShortTermLosesTheMatchesOfAClearedSavedCopy() async {
        var state = BrowseFixtures.state(SampleName.photos, title: SampleName.photos, items: [photo])
        state.phase = .loading
        state.isShowingCachePaint = true
        state.search.searchQuery = TestSearch.shortTerm
        state.search.searchResults = [photoMatch]
        let error = FilesClientError.server(statusCode: 404)
        let store = BrowseFixtures.store(state)

        await store.send(.itemsResponse(.failure(error))) {
            $0.listingFailure = .folderMissing
            $0.isShowingCachePaint = false
            $0.items = []
            $0.access = nil
            $0.phase = .failed(error.userMessage)
        }
        await store.receive(\.search.listingChanged) {
            $0.search.inputs = $0.searchInputs
            $0.search.searchResults = []
        }
        await store.receive(.delegate(.listingAnswered(.notFound)))
    }

    func answeredSearchState() -> BrowseFeature.State {
        var state = loadedState()
        state.items = [photo]
        state.search.searchQuery = TestSearch.term
        state.search.searchResults = [deepHit]
        state.search.searchAnsweredTerm = TestSearch.term
        state.search.searchPhase = .loaded
        return state
    }

    @Test("Refreshing while searching refreshes the results at once and keeps them on screen meanwhile")
    func refreshingWhileSearchingRefreshesTheResults() async {
        let state = answeredSearchState()
        let refreshed = SearchResultItem(
            name: Constants.refreshedName,
            path: SampleName.photos,
            kind: SearchResultItem.fileKind
        )
        let search = AsyncGate()
        let favorites = AsyncGate()
        let queries = LockIsolated<[String]>([])
        let store = BrowseFixtures.store(state) {
            $0.continuousClock = TestClock()
            $0.serveEmptyFolders()
            $0.serveListing([photo])
            $0.holdFavorites(favorites)
            $0.filesClient.search = { _, _, query, _ in
                queries.withValue { $0.append(query) }
                try await search.wait()
                return [refreshed]
            }
        }

        await store.send(.refreshButtonTapped) {
            $0.phase = .loading
        }
        await store.receive(\.search.refreshRequested) {
            $0.search.searchPhase = .loading
        }
        await store.receive(\.itemsResponse.success) {
            $0.phase = .loaded
            $0.access = BrowseTestSupport.readOnlyAccess
        }
        await receiveListingSettled(store)
        search.open()
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchPhase = .loaded
            $0.search.searchResults = [refreshed]
        }
        favorites.open()
        await store.receive(\.favoritesResponse) { $0.hasLoadedFavorites = true }
        #expect(queries.value == [TestSearch.term])
    }
}
