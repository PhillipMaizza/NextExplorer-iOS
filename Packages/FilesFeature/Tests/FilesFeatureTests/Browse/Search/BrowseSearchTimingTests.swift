import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

/// When Browse asks the server: typing waits out the debounce, a term the server would read the
/// same never asks again, and a tap asks at once.
@Suite(.isolatedDependencies)
@MainActor
struct BrowseSearchTimingTests {
    private enum Constants {
        static let termWithSpace = "vac "
        /// Two emoji: two characters to Swift, four UTF16 units to the server's `q.length`.
        static let emojiTerm = "👍👍"
    }

    private let hit = SearchResultItem(
        name: SampleName.vacationJPG,
        path: SampleName.photos,
        kind: SearchResultItem.fileKind
    )

    /// A store whose server search records each term it was asked and answers `page`.
    private func searchingStore(
        _ state: BrowseFeature.State = BrowseFixtures.state(),
        clock: TestClock<Duration>,
        queries: LockIsolated<[String]>,
        page: SearchPage? = nil
    ) -> TestStoreOf<BrowseFeature> {
        let answer = page ?? SearchPage(items: [hit])
        return BrowseFixtures.store(state) {
            $0.continuousClock = clock
            $0.filesClient.search = { _, _, query, _ in
                queries.withValue { $0.append(query) }
                return answer
            }
        }
    }

    private func type(_ query: String, into store: TestStoreOf<BrowseFeature>) async {
        await store.send(.search(.searchQueryChanged(query))) {
            $0.search.searchQuery = query
        }
        await store.receiveSearchStart {
            $0.search.searchResults = []
            $0.search.searchPhase = .loading
        }
    }

    @Test("Typing waits 350 ms before asking the server, and not a moment less")
    func typingWaitsOutTheDebounceExactly() async {
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = searchingStore(clock: clock, queries: queries)

        await type(TestSearch.term, into: store)
        await clock.advance(by: TestSearchTiming.justBeforeDebounce)
        #expect(queries.value.isEmpty)

        await clock.advance(by: TestSearchTiming.lastMoment)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchAnsweredTerm = TestSearch.term
            $0.search.searchPhase = .loaded
            $0.search.searchResults = [hit]
        }
        #expect(queries.value == [TestSearch.term])
    }

    @Test("Each keystroke restarts the wait, so a burst of typing asks once, for the last term")
    func eachKeystrokeRestartsTheWait() async {
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = searchingStore(clock: clock, queries: queries)

        await type(TestSearch.term, into: store)
        await clock.advance(by: TestSearchTiming.partOfDebounce)
        await store.send(.search(.searchQueryChanged(TestSearch.longerTerm))) {
            $0.search.searchQuery = TestSearch.longerTerm
        }
        await store.receive(\.search.delegate.inputsWanted)
        await store.receive(\.search.inputsProvided)
        await clock.advance(by: TestSearchTiming.partOfDebounce)
        #expect(queries.value.isEmpty)

        await clock.advance(by: TestSearchTiming.restOfDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchAnsweredTerm = TestSearch.longerTerm
            $0.search.searchPhase = .loaded
            $0.search.searchResults = [hit]
        }
        #expect(queries.value == [TestSearch.longerTerm])
    }

    @Test("A typed space leaves the server's term unchanged, so the pending search keeps its wait")
    func aTypedSpaceKeepsThePendingSearch() async {
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = searchingStore(clock: clock, queries: queries)

        await type(TestSearch.term, into: store)
        await clock.advance(by: TestSearchTiming.partOfDebounce)
        await store.send(.search(.searchQueryChanged(Constants.termWithSpace))) {
            $0.search.searchQuery = Constants.termWithSpace
        }
        await clock.advance(by: TestSearchTiming.restOfDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchAnsweredTerm = TestSearch.term
            $0.search.searchPhase = .loaded
            $0.search.searchResults = [hit]
        }
        #expect(queries.value == [TestSearch.term])
    }

    @Test("A space typed after Show more keeps the wider results and asks nothing")
    func aSpaceAfterShowMoreKeepsTheWiderResults() async {
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = searchingStore(
            clock: clock,
            queries: queries,
            page: SearchPage(items: [hit], isComplete: false, limit: 100)
        )

        await type(TestSearch.term, into: store)
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchAnsweredTerm = TestSearch.term
            $0.search.searchPhase = .loaded
            $0.search.searchResults = [hit]
            $0.search.searchShortfall = .firstOnly(count: 100)
        }
        await store.send(.search(.searchShowMoreButtonTapped)) {
            $0.search.searchLimit = 300
            $0.search.searchPhase = .loading
        }
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchAnsweredTerm = TestSearch.term
            $0.search.searchPhase = .loaded
        }

        await store.send(.search(.searchQueryChanged(Constants.termWithSpace))) {
            $0.search.searchQuery = Constants.termWithSpace
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.finish()
        #expect(queries.value == [TestSearch.term, TestSearch.term])
    }

    @Test("Choosing the scope already in use changes nothing and asks nothing")
    func choosingTheSameScopeIsANoOp() async {
        var state = BrowseFixtures.state(SampleName.photos)
        state.search.searchQuery = TestSearch.term
        state.search.searchResults = [hit]
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = searchingStore(state, clock: clock, queries: queries)

        await store.send(.search(.searchScopeChanged(.thisFolder)))
        await clock.advance(by: FilesClient.searchDebounce)
        await store.finish()
        #expect(queries.value.isEmpty)
    }

    @Test("A term is long enough the way the server counts it, so two emoji are searched")
    func lengthIsCountedLikeTheServer() async {
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = searchingStore(clock: clock, queries: queries)

        await type(Constants.emojiTerm, into: store)
        #expect(!store.state.isSearchTermTooShort)
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchAnsweredTerm = Constants.emojiTerm
            $0.search.searchPhase = .loaded
            $0.search.searchResults = [hit]
        }
        #expect(queries.value == [Constants.emojiTerm])
    }

    @Test("A search is pending from the keystroke until the server answers, and never for a short term")
    func aSearchIsPendingUntilTheServerAnswers() async {
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = searchingStore(clock: clock, queries: queries)

        await store.send(.search(.searchQueryChanged(TestSearch.shortTerm))) {
            $0.search.searchQuery = TestSearch.shortTerm
        }
        await store.receiveSearchStart {
            $0.search.searchResults = []
        }
        await store.receive(\.search.searchSavedItemsLoaded) {
            $0.search.searchSavedItems = [:]
        }
        #expect(!store.state.isSearchPending)

        await type(TestSearch.term, into: store)
        #expect(store.state.isSearchPending)
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchAnsweredTerm = TestSearch.term
            $0.search.searchPhase = .loaded
            $0.search.searchResults = [hit]
        }
        #expect(!store.state.isSearchPending)
    }

    @Test("An earlier term's answer landing late is dropped and the typed term is asked at once")
    func anEarlierTermsLateAnswerIsDroppedAndTheTypedTermAskedAgain() async {
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = searchingStore(clock: clock, queries: queries)

        await type(TestSearch.longerTerm, into: store)
        await store.send(.search(.searchResultsResponse(.success(SearchPage(items: [hit])), term: TestSearch.term)))
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchAnsweredTerm = TestSearch.longerTerm
            $0.search.searchPhase = .loaded
            $0.search.searchResults = [hit]
        }
        #expect(queries.value == [TestSearch.longerTerm], "asked without waiting out the debounce")

        await store.send(.search(.searchResultsResponse(.success(SearchPage(items: [])), term: TestSearch.term)))
        #expect(queries.value == [TestSearch.longerTerm], "nothing pending, so nothing is asked again")
    }

    @Test("An earlier term's late failure neither fails the typed term nor reads the saved listings")
    func anEarlierTermsLateFailureIsDropped() async {
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = searchingStore(clock: clock, queries: queries)

        await type(TestSearch.longerTerm, into: store)
        await store.send(.search(.searchResultsResponse(.failure(.offline), term: TestSearch.term)))
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchAnsweredTerm = TestSearch.longerTerm
            $0.search.searchPhase = .loaded
            $0.search.searchResults = [hit]
        }
        #expect(queries.value == [TestSearch.longerTerm])
    }
}
