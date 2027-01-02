import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesSpotlight
import FilesSupport
import Foundation
import Testing
import TestUtils

/// The Mac search panel: typing waits out the debounce, only the newest term is answered, Show more
/// widens at once, the arrow keys wrap, and Return opens the highlighted hit or the first.
@Suite(.isolatedDependencies)
@MainActor
struct SpotlightFeatureTests {
    enum Constants {
        static let secondStep = 300
        static let lastStep = 500
    }

    let folderHit = SearchResultItem(
        name: SampleName.photos,
        path: "",
        kind: SearchResultItem.directoryKind
    )
    let fileHit = SearchResultItem(
        name: SampleName.vacationJPG,
        path: SampleName.photos,
        kind: SearchResultItem.fileKind
    )
    let otherHit = SearchResultItem(
        name: SampleName.notesText,
        path: SampleName.documents,
        kind: SearchResultItem.fileKind
    )

    func state(basePath: String = SampleName.documents) -> SpotlightFeature.State {
        SpotlightFeature.State(serverURL: TestHost.serverURL, basePath: basePath)
    }

    struct Ask: Equatable {
        let path: String
        let query: String
        let limit: Int?
    }

    func store(
        _ state: SpotlightFeature.State,
        clock: TestClock<Duration>,
        asked: LockIsolated<[Ask]> = LockIsolated([]),
        page: SearchPage
    ) -> TestStoreOf<SpotlightFeature> {
        TestStore(initialState: state) {
            SpotlightFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.offlineFileStore = .inMemory(copyMetadata: [:])
            $0.filesClient.search = { _, path, query, limit in
                asked.withValue { $0.append(Ask(path: path, query: query, limit: limit)) }
                return page
            }
        }
    }

    func loaded(
        _ hits: [SearchResultItem],
        activeIndex: Int? = nil,
        shortfall: SearchShortfall? = nil,
        limit: Int = FilesClient.searchLimitSteps[0]
    ) -> SpotlightFeature.State {
        var state = state()
        state.query = TestSearch.term
        state.phase = .loaded
        state.results = IdentifiedArray(hits, uniquingIDsWith: { first, _ in first })
        state.highlight = activeIndex.map { .keyboard($0) }
        state.shortfall = shortfall
        state.limit = limit
        return state
    }

    @Test("A term shorter than the server accepts is never sent and clears the answer")
    func shortTermAsksNothing() async {
        let clock = TestClock<Duration>()
        let asked = LockIsolated<[Ask]>([])
        var start = loaded([fileHit])
        start.query = TestSearch.term
        let store = store(start, clock: clock, asked: asked, page: SearchPage(items: [fileHit]))

        await store.send(.queryChanged(TestSearch.shortTerm)) {
            $0.query = TestSearch.shortTerm
            $0.results = []
            $0.phase = .idle
        }
        await clock.advance(by: .seconds(1))
        #expect(asked.value.isEmpty)
    }

    @Test("An earlier term's answer landing late is dropped and the typed term is asked at once")
    func anEarlierTermsLateAnswerIsDroppedAndTheTypedTermAskedAgain() async {
        let clock = TestClock<Duration>()
        let asked = LockIsolated<[Ask]>([])
        let store = store(state(basePath: ""), clock: clock, asked: asked, page: SearchPage(items: [fileHit]))

        await store.send(.queryChanged(TestSearch.longerTerm)) {
            $0.query = TestSearch.longerTerm
            $0.phase = .loading
        }
        await store.send(.searchResponse(.success(SearchPage(items: [otherHit])), term: TestSearch.term))
        await store.receive(\.searchResponse) {
            $0.results = [fileHit]
            $0.phase = .loaded
        }
        await store.receive(\.onDeviceComputed)
        #expect(asked.value.map(\.query) == [TestSearch.longerTerm], "asked without waiting out the debounce")
    }

    @Test("Typing waits 350 ms, then asks the folder and everywhere with the first limit")
    func typingWaitsThenAsks() async {
        let clock = TestClock<Duration>()
        let asked = LockIsolated<[Ask]>([])
        let store = store(state(), clock: clock, asked: asked, page: SearchPage(items: [folderHit, fileHit]))

        await store.send(.queryChanged(TestSearch.term)) {
            $0.query = TestSearch.term
            $0.phase = .loading
        }
        await clock.advance(by: TestSearchTiming.justBeforeDebounce)
        #expect(asked.value.isEmpty)

        await clock.advance(by: TestSearchTiming.lastMoment)
        await store.receive(\.searchResponse) {
            $0.results = [folderHit, fileHit]
            $0.phase = .loaded
        }
        await store.receive(\.onDeviceComputed)
        #expect(Set(asked.value.map(\.path)) == ["", SampleName.documents])
        #expect(asked.value.allSatisfy { $0.query == TestSearch.term && $0.limit == FilesClient.searchLimitSteps[0] })
    }

    @Test("The folder's hits come first, then the rest, each listed once")
    func folderHitsComeFirst() async {
        let clock = TestClock<Duration>()
        let store = TestStore(initialState: state()) {
            SpotlightFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.offlineFileStore = .inMemory(copyMetadata: [:])
            $0.filesClient.search = { [folderHit, fileHit, otherHit] _, path, _, _ in
                path.isEmpty ? SearchPage(items: [folderHit, fileHit, otherHit]) : SearchPage(items: [otherHit])
            }
        }

        await store.send(.queryChanged(TestSearch.term)) {
            $0.query = TestSearch.term
            $0.phase = .loading
        }
        await clock.advance(by: .milliseconds(350))
        await store.receive(\.searchResponse) {
            $0.results = [otherHit, folderHit, fileHit]
            $0.phase = .loaded
        }
        await store.receive(\.onDeviceComputed)
    }

    @Test("A folder that cannot be searched still lists everything the wider search found")
    func folderSearchFailureKeepsTheWiderAnswer() async {
        let clock = TestClock<Duration>()
        let store = TestStore(initialState: state()) {
            SpotlightFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.offlineFileStore = .inMemory(copyMetadata: [:])
            $0.filesClient.search = { [folderHit, fileHit] _, path, _, _ in
                guard path.isEmpty else { throw FilesClientError.forbidden(message: nil) }
                return SearchPage(items: [folderHit, fileHit])
            }
        }

        await store.send(.queryChanged(TestSearch.term)) {
            $0.query = TestSearch.term
            $0.phase = .loading
        }
        await clock.advance(by: .milliseconds(350))
        await store.receive(\.searchResponse) {
            $0.results = [folderHit, fileHit]
            $0.phase = .loaded
        }
        await store.receive(\.onDeviceComputed)
    }

    @Test("At the root one search asks everywhere")
    func rootAsksOnce() async {
        let clock = TestClock<Duration>()
        let asked = LockIsolated<[Ask]>([])
        let store = store(state(basePath: ""), clock: clock, asked: asked, page: SearchPage(items: [fileHit]))

        await store.send(.queryChanged(TestSearch.term)) {
            $0.query = TestSearch.term
            $0.phase = .loading
        }
        await clock.advance(by: .milliseconds(350))
        await store.receive(\.searchResponse) {
            $0.results = [fileHit]
            $0.phase = .loaded
        }
        await store.receive(\.onDeviceComputed)
        #expect(asked.value.map(\.path) == [""])
    }

    @Test("Offline matches keep the folder's first, in their ranked order")
    func folderFirstPartition() {
        #expect(SpotlightFeature.folderFirst([folderHit, fileHit, otherHit], below: SampleName.documents)
            == [otherHit, folderHit, fileHit])
        #expect(SpotlightFeature.folderFirst([folderHit, fileHit], below: "") == [folderHit, fileHit])
    }

    @Test("A newer term replaces the one still waiting, so only it is asked")
    func newestTermWins() async {
        let clock = TestClock<Duration>()
        let asked = LockIsolated<[Ask]>([])
        let store = store(state(), clock: clock, asked: asked, page: SearchPage(items: [fileHit]))

        await store.send(.queryChanged(TestSearch.term)) {
            $0.query = TestSearch.term
            $0.phase = .loading
        }
        await clock.advance(by: TestSearchTiming.partOfDebounce)
        await store.send(.queryChanged(TestSearch.longerTerm)) {
            $0.query = TestSearch.longerTerm
        }
        await clock.advance(by: .milliseconds(350))
        await store.receive(\.searchResponse) {
            $0.results = [fileHit]
            $0.phase = .loaded
        }
        await store.receive(\.onDeviceComputed)
        #expect(Set(asked.value.map(\.query)) == [TestSearch.longerTerm])
    }

    @Test("A failed search says why and clears the list")
    func failureShowsMessage() async {
        let clock = TestClock<Duration>()
        let store = TestStore(initialState: loaded([fileHit])) {
            SpotlightFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.filesClient.search = { _, _, _, _ in throw FilesClientError.network(TestHost.example) }
        }

        await store.send(.queryChanged(TestSearch.longerTerm)) {
            $0.query = TestSearch.longerTerm
            $0.phase = .loading
        }
        await clock.advance(by: .milliseconds(350))
        await store.receive(\.searchResponse) {
            $0.results = []
            $0.phase = .failed(searchFailureMessage(.network(TestHost.example)))
        }
    }

    @Test("Hits the server repeats are listed once")
    func duplicateHitsAreListedOnce() async {
        let clock = TestClock<Duration>()
        let store = store(state(), clock: clock, page: SearchPage(items: [fileHit, fileHit, otherHit]))

        await store.send(.queryChanged(TestSearch.term)) {
            $0.query = TestSearch.term
            $0.phase = .loading
        }
        await clock.advance(by: .milliseconds(350))
        await store.receive(\.searchResponse) {
            $0.results = [fileHit, otherHit]
            $0.phase = .loaded
        }
        await store.receive(\.onDeviceComputed)
    }

    @Test("Hits kept on the device are listed first, and the arrow keys follow that order")
    func onDeviceHitsComeFirst() async {
        var state = loaded([folderHit, fileHit, otherHit])
        state.onDeviceIDs = [otherHit.id]
        let store = TestStore(initialState: state) { SpotlightFeature() }

        #expect(store.state.displayed == [otherHit, folderHit, fileHit])
        await store.send(.selectionMoved(.down)) { $0.highlight = .keyboard(1) }
        await store.send(.submitted)
        await store.receive(.delegate(.openResult(folderHit)))
    }

    @Test("Return waits for the typed term's answer instead of opening the earlier term's first hit")
    func returnNeverOpensAnEarlierTermsHit() async {
        let clock = TestClock<Duration>()
        let store = store(loaded([otherHit]), clock: clock, page: SearchPage(items: [fileHit]))

        await store.send(.queryChanged(TestSearch.longerTerm)) {
            $0.query = TestSearch.longerTerm
            $0.phase = .loading
        }
        await store.send(.submitted)

        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.searchResponse) {
            $0.results = [fileHit]
            $0.phase = .loaded
        }
        await store.receive(\.onDeviceComputed)
        await store.send(.submitted)
        await store.receive(.delegate(.openResult(fileHit)))
    }

    @Test("Return still opens what is listed while Show more widens the same search")
    func returnOpensAListedHitWhileWidening() async {
        var start = loaded([fileHit], limit: Constants.secondStep)
        start.phase = .loading
        let store = TestStore(initialState: start) { SpotlightFeature() }

        await store.send(.submitted)
        await store.receive(.delegate(.openResult(fileHit)))
    }

    @Test("A space typed after an answered term keeps its hits and asks nothing")
    func aTrailingSpaceAsksNothing() async {
        let clock = TestClock<Duration>()
        let asked = LockIsolated<[Ask]>([])
        let store = store(
            loaded([fileHit], activeIndex: 0), clock: clock, asked: asked, page: SearchPage(items: [fileHit])
        )

        await store.send(.queryChanged(TestSearch.term + " ")) { $0.query = TestSearch.term + " " }
        await clock.advance(by: FilesClient.searchDebounce)
        #expect(asked.value.isEmpty)
    }

    @Test("Return after a failed search asks again at once")
    func returnRetriesAFailedSearch() async {
        var failed = state(basePath: "")
        failed.query = TestSearch.term
        failed.phase = .failed(searchFailureMessage(.offline))
        let store = store(failed, clock: TestClock(), page: SearchPage(items: []))

        await store.send(.submitted) { $0.phase = .loading }
        await store.receive(\.searchResponse) { $0.phase = .loaded }
    }
}
