import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseSearchTests {
    enum Constants {
        static let reportTerm = TestValue.report
        static let payslips = "Payslips"
        static let vacation2024 = "Vacation 2024"
        static let zeta = "zeta"
        static let zetas = "zetas"
    }

    // MARK: Recursive backend search, instant client pre-fill

    @Test(
        "Searching this folder fills in matches from the loaded items at once, then asks the server scoped to the folder"
    )
    func thisFolderSearchPreFillsFromLoadedItemsThenHitsTheBackendScopedToTheCurrentDirectory() async {
        let loadedMatch = BrowseFixtures.file(SampleName.vacationJPG, in: SampleName.photos)
        let loadedNonMatch = BrowseFixtures.file(SampleName.notesText, in: SampleName.photos)
        let deepHit = BrowseFixtures.deepSearchHit
        let clock = TestClock()
        let scopePath = LockIsolated<[String]>([])
        let store = BrowseFixtures.store(BrowseFixtures.state(
            SampleName.photos,
            title: SampleName.photos,
            items: [loadedMatch, loadedNonMatch]
        )) {
            $0.continuousClock = clock
            $0.filesClient.search = { _, path, _, _ in
                scopePath.withValue { $0.append(path) }
                return [deepHit]
            }
        }

        await store.send(.search(.searchQueryChanged(TestSearch.term))) {
            $0.search.searchQuery = TestSearch.term
        }
        await store.receiveSearchStart {
            $0.search.searchResults = [SearchResultItem(
                name: SampleName.vacationJPG,
                path: SampleName.photos,
                kind: SearchResultItem.fileKind
            )]
            $0.search.searchPhase = .loading
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchAnsweredTerm = TestSearch.term
            $0.search.searchPhase = .loaded
            $0.search.searchResults = [deepHit]
        }
        #expect(scopePath.value == [SampleName.photos])
    }

    @Test("A query shorter than the minimum keeps the instant matches and never asks the server")
    func queriesShorterThanTheServerMinimumKeepTheInstantMatchesWithoutASearchRequest() async {
        let clock = TestClock()
        let calls = LockIsolated(0)
        let store = BrowseFixtures.store(BrowseFixtures.state(
            title: TestFolder.files,
            items: [BrowseFixtures.folder(Constants.payslips)]
        )) {
            $0.continuousClock = clock
            $0.filesClient.search = { _, _, _, _ in
                calls.withValue { $0 += 1 }
                return []
            }
        }

        // One character is never searched, so the instant match is all there is.
        await store.send(.search(.searchQueryChanged("p"))) {
            $0.search.searchQuery = "p"
        }
        await store.receiveSearchStart {
            $0.search.searchResults = [SearchResultItem(
                name: Constants.payslips,
                path: "",
                kind: SearchResultItem.directoryKind
            )]
        }
        await store.receive(\.search.searchSavedItemsLoaded) {
            $0.search.searchSavedItems = [:]
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.finish()
        #expect(calls.value == 0)
    }

    @Test("Favorites matching the query show at once within the scope, before the server answers")
    func matchingFavoritesShowInstantlyWithinTheScope() async {
        var state = BrowseFixtures.state(SampleName.photos, title: SampleName.photos)
        state.favoritePaths = ["Photos/Trips/Vacation 2024", "Work/Vacation Plans", "Photos/Album"]
        let clock = TestClock()
        let store = BrowseFixtures.store(state) {
            $0.continuousClock = clock
            $0.filesClient.search = { _, _, _, _ in [] }
        }

        // "This Folder": only the favorite under Photos, ready to open before the backend answers.
        await store.send(.search(.searchQueryChanged(TestSearch.term))) {
            $0.search.searchQuery = TestSearch.term
        }
        await store.receiveSearchStart {
            $0.search.searchResults = [SearchResultItem(
                name: Constants.vacation2024,
                path: TestSearch.deepHitPath,
                kind: SearchResultItem.directoryKind
            )]
            $0.search.searchPhase = .loading
        }
        // "Everywhere": every matching favorite. A tap asks at once, replacing the pending search.
        await store.send(.search(.searchScopeChanged(.everywhere))) {
            $0.search.searchScope = .everywhere
        }
        await store.receiveSearchStart {
            $0.search.searchResults = [
                SearchResultItem(
                    name: Constants.vacation2024,
                    path: TestSearch.deepHitPath,
                    kind: SearchResultItem.directoryKind
                ),
                SearchResultItem(
                    name: "Vacation Plans",
                    path: FilesFeatureTestValue.workFolder,
                    kind: SearchResultItem.directoryKind
                ),
            ]
        }
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchAnsweredTerm = TestSearch.term
            $0.search.searchPhase = .loaded
            $0.search.searchResults = []
        }
    }

    @Test("Sending the same query again changes nothing and does not search again, so results do not flash")
    func reSendingTheSameQueryIsANoOpSoResultsDoNotFlash() async {
        let deepHit = BrowseFixtures.deepSearchHit
        let clock = TestClock()
        let calls = LockIsolated(0)
        let store = BrowseFixtures.store(BrowseFixtures.state(SampleName.photos, title: SampleName.photos)) {
            $0.continuousClock = clock
            $0.filesClient.search = { _, _, _, _ in
                calls.withValue { $0 += 1 }
                return [deepHit]
            }
        }

        await store.send(.search(.searchQueryChanged(TestSearch.term))) {
            $0.search.searchQuery = TestSearch.term
        }
        await store.receiveSearchStart {
            $0.search.searchResults = []
            $0.search.searchPhase = .loading
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchAnsweredTerm = TestSearch.term
            $0.search.searchPhase = .loaded
            $0.search.searchResults = [deepHit]
        }
        // A focus change or keyboard dismiss re-sends the same text through the binding.
        await store.send(.search(.searchQueryChanged(TestSearch.term)))
        await clock.advance(by: FilesClient.searchDebounce)
        await store.finish()
        #expect(calls.value == 1)
    }

    @Test("A whitespace only query counts as empty and never reaches the server")
    func aWhitespaceOnlyQueryIsTreatedAsEmptyAndNeverHitsTheBackend() async {
        let clock = TestClock()
        let calls = LockIsolated(0)
        let store = BrowseFixtures.store {
            $0.continuousClock = clock
            $0.filesClient.search = { _, _, _, _ in
                calls.withValue { $0 += 1 }
                return []
            }
        }

        await store.send(.search(.searchQueryChanged(TestValue.blank))) {
            $0.search.searchQuery = TestValue.blank
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.finish()
        #expect(calls.value == 0)
    }

    @Test("Searching everywhere asks the server from the root, whatever folder is open")
    func everywhereSearchHitsTheBackendFromTheRoot() async {
        var state = BrowseFixtures.state(SampleName.photos, title: SampleName.photos)
        state.search.searchScope = .everywhere
        let result = SearchResultItem(
            name: SampleName.vacationJPG,
            path: SampleName.photos,
            kind: SearchResultItem.fileKind
        )
        let clock = TestClock()
        let scopePath = LockIsolated<[String]>([])
        let store = BrowseFixtures.store(state) {
            $0.continuousClock = clock
            $0.filesClient.search = { _, path, _, _ in
                scopePath.withValue { $0.append(path) }
                return [result]
            }
        }

        // No loaded items, so the pre-fill is empty; the network result fills the list.
        await store.send(.search(.searchQueryChanged(TestSearch.term))) {
            $0.search.searchQuery = TestSearch.term
        }
        await store.receiveSearchStart {
            $0.search.searchResults = []
            $0.search.searchPhase = .loading
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchAnsweredTerm = TestSearch.term
            $0.search.searchPhase = .loaded
            $0.search.searchResults = [result]
        }
        #expect(scopePath.value == [""])
    }

    @Test("Clearing the query before the debounce ends cancels the pending search and clears the results")
    func clearingTheSearchQueryCancelsAnInFlightSearchAndClearsResults() async {
        let clock = TestClock()
        let calls = LockIsolated(0)
        let store = BrowseFixtures.store(BrowseFixtures.state(items: [BrowseFixtures.file(SampleName.vacationJPG)])) {
            $0.continuousClock = clock
            $0.filesClient.search = { _, _, _, _ in
                calls.withValue { $0 += 1 }
                return []
            }
        }

        await store.send(.search(.searchQueryChanged(TestSearch.term))) {
            $0.search.searchQuery = TestSearch.term
        }
        await store.receiveSearchStart {
            $0.search.searchResults = [SearchResultItem(
                name: SampleName.vacationJPG,
                path: "",
                kind: SearchResultItem.fileKind
            )]
            $0.search.searchPhase = .loading
        }
        await store.send(.search(.searchQueryChanged(""))) {
            $0.search.searchQuery = ""
        }
        await store.receiveSearchStart {
            $0.search.searchResults = nil
            $0.search.searchPhase = .idle
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.finish()
        #expect(calls.value == 0)
    }

    @Test("Retyping before the debounce ends searches only for the latest text")
    func rapidRetypingOnlyDeliversResultsForTheLatestQuery() async {
        // Regression: cancelling the previous keystroke's debounced request must leave only the latest one.
        let result = SearchResultItem(name: "vacation-2.jpg", path: TestFolder.trips, kind: SearchResultItem.fileKind)
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = BrowseFixtures.store(BrowseFixtures.state(items: [BrowseFixtures.file(SampleName.vacationJPG)])) {
            $0.continuousClock = clock
            $0.filesClient.search = { _, _, query, _ in
                queries.withValue { $0.append(query) }
                return [result]
            }
        }

        // Both long enough to search, so both would really be sent.
        await store.send(.search(.searchQueryChanged(TestSearch.term))) {
            $0.search.searchQuery = TestSearch.term
        }
        await store.receiveSearchStart {
            $0.search.searchResults = [SearchResultItem(
                name: SampleName.vacationJPG,
                path: "",
                kind: SearchResultItem.fileKind
            )]
            $0.search.searchPhase = .loading
        }
        await store.send(.search(.searchQueryChanged(TestSearch.longerTerm))) {
            $0.search.searchQuery = TestSearch.longerTerm
        }
        await store.receive(\.search.delegate.inputsWanted)
        await store.receive(\.search.inputsProvided)
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchAnsweredTerm = TestSearch.longerTerm
            $0.search.searchPhase = .loaded
            $0.search.searchResults = [result]
        }
        await store.finish()
        #expect(queries.value == [TestSearch.longerTerm])
    }

    // MARK: Ranking, show more, shortfalls

    // MARK: Opening a result
}
