import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct FavoriteSearchFeatureTests: FavoritesTestSupport {
    private enum Constants {
        static let hiddenPhoto = ".internet.jpg"
        static let keptPlan = "vacation-plan.pdf"
        static let noMatchTerm = "zzzzzz"
    }

    private let term = "internet"
    private let hit = SearchResultItem(name: "internet.pdf", path: TestFolder.bills, kind: SearchResultItem.fileKind)

    private func state(
        query: String = "internet",
        results: IdentifiedArrayOf<SearchResultItem>? = nil,
        phase: DataPhase = .idle,
        paths: [String] = [TestFolder.bills]
    ) -> FavoriteSearchFeature.State {
        var state = FavoriteSearchFeature.State(serverURL: serverURL, cacheScope: "", favoritePaths: paths)
        state.searchQuery = query
        state.fileSearchResults = results
        state.searchPhase = phase
        return state
    }

    private func store(
        _ state: FavoriteSearchFeature.State,
        clock: TestClock<Duration> = TestClock(),
        search: @escaping @Sendable (String) async throws -> [SearchResultItem] = { _ in [] }
    ) -> TestStoreOf<FavoriteSearchFeature> {
        TestStore(initialState: state) {
            FavoriteSearchFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.filesClient.search = { _, path, _, _ in try await SearchPage(items: search(path)) }
        }
    }

    @Test("A new term shows the skeleton, waits out the debounce and lands ranked results")
    func newTermSearchesAfterTheDebounce() async {
        let clock = TestClock()
        let hit = hit
        let store = store(state(query: ""), clock: clock) { _ in [hit] }

        await store.send(.searchQueryChanged(term)) { $0.searchQuery = "internet"; $0.searchPhase = .loading }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.fileSearchResponse) {
            $0.fileSearchResults = [hit]
            $0.searchPhase = .loaded
        }
    }

    @Test("The same term again, or a space after it, neither cancels nor restarts the search")
    func sameTermIsIgnored() async {
        let store = store(state(results: [hit], phase: .loaded))
        await store.send(.searchQueryChanged("internet ")) { $0.searchQuery = "internet " }
    }

    @Test("A term typed over a running search replaces it, so only the last answer lands")
    func newTermCancelsTheRunningSearch() async {
        let clock = TestClock()
        let asked = LockIsolated<[String]>([])
        let store = store(state(query: ""), clock: clock) { _ in
            asked.withValue { $0.append("asked") }
            return []
        }

        await store.send(.searchQueryChanged("inter")) { $0.searchQuery = "inter"; $0.searchPhase = .loading }
        await clock.advance(by: FilesClient.searchDebounce / 2)
        await store.send(.searchQueryChanged("internet")) { $0.searchQuery = "internet" }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.fileSearchResponse) {
            $0.fileSearchResults = []
            $0.searchPhase = .loaded
        }
        #expect(asked.value.count == 1)
    }

    @Test("A term too short to search clears the results and the category pick and stops the search")
    func unsearchableTermClears() async {
        var initial = state(results: [hit], phase: .loaded)
        initial.selectedSearchCategories = [.image]
        let store = store(initial)
        await store.send(.searchQueryChanged("b")) {
            $0.searchQuery = "b"
            $0.fileSearchResults = nil
            $0.selectedSearchCategories = []
            $0.searchPhase = .idle
        }
    }

    @Test("With no favorites the search answers empty at once and asks nothing")
    func noFavoritesAnswersEmpty() async {
        let store = store(state(query: "", paths: []))
        await store.send(.searchQueryChanged(term)) {
            $0.searchQuery = "internet"
            $0.fileSearchResults = []
            $0.searchPhase = .loaded
        }
    }

    @Test("An answer for an earlier term while a search is running starts the current term again")
    func staleAnswerWhileLoadingRestarts() async {
        let hit = hit
        let store = store(state(phase: .loading)) { _ in [hit] }
        await store.send(.fileSearchResponse(.success([]), term: "inter"))
        await store.receive(\.fileSearchResponse) {
            $0.fileSearchResults = [hit]
            $0.searchPhase = .loaded
        }
    }

    @Test("An answer for an earlier term once the current one landed is dropped")
    func staleAnswerWhenLoadedIsDropped() async {
        let store = store(state(results: [hit], phase: .loaded))
        await store.send(.fileSearchResponse(.success([]), term: "inter"))
    }

    @Test("A fresh answer drops category picks the new results no longer have")
    func responseDropsMissingCategories() async {
        var initial = state(results: [hit], phase: .loading)
        initial.selectedSearchCategories = [.image]
        let store = store(initial)
        await store.send(.fileSearchResponse(.success([hit]), term: "internet")) {
            $0.selectedSearchCategories = []
            $0.searchPhase = .loaded
        }
    }

    @Test("A failed search with nothing shown fails the phase and stays off the toast")
    func failureWithoutResultsFailsThePhase() async {
        let store = store(state(phase: .loading))
        await store.send(.fileSearchResponse(.failure(.rateLimited), term: "internet")) {
            $0.searchPhase = .failure(.rateLimited)
        }
    }

    @Test("A failed refresh over shown results keeps them and reports the message to the parent")
    func failureOverResultsDelegates() async {
        let store = store(state(results: [hit], phase: .loading))
        await store.send(.fileSearchResponse(.failure(.rateLimited), term: "internet")) {
            $0.searchPhase = .loaded
        }
        await store.receive(.delegate(.failed(FilesClientError.rateLimited.userMessage)))
    }

    @Test("A search that errors on every favorite while online fails with that error")
    func everyFavoriteFailingFails() async {
        let clock = TestClock()
        let store = store(state(phase: .loading), clock: clock) { _ in throw FilesClientError.rateLimited }
        await store.send(.searchRetryButtonTapped)
        await store.receive(\.fileSearchResponse) { $0.searchPhase = .failure(.rateLimited) }
    }

    @Test("Offline with nothing saved below the favorites fails as offline")
    func offlineWithNothingSavedFails() async {
        let store = store(state(phase: .loading)) { _ in throw FilesClientError.offline }
        await store.send(.searchRetryButtonTapped)
        await store.receive(\.fileSearchResponse) { $0.searchPhase = .failure(.offline) }
    }

    @Test("Retry asks again at once, with no debounce, and shows the skeleton")
    func retryAsksAtOnce() async {
        let hit = hit
        let store = store(state(phase: .failure(.offline))) { _ in [hit] }
        await store.send(.searchRetryButtonTapped) { $0.searchPhase = .loading }
        await store.receive(\.fileSearchResponse) {
            $0.fileSearchResults = [hit]
            $0.searchPhase = .loaded
        }
    }

    @Test(
        "A fresh answer keeps a picked category that only a hidden file has only while hidden files show",
        arguments: [false, true]
    )
    func hiddenFileCategoryFollowsThePreference(showsHidden: Bool) async {
        let hiddenPhoto = SearchResultItem(
            name: Constants.hiddenPhoto,
            path: TestFolder.bills,
            kind: SearchResultItem.fileKind
        )
        var initial = state(phase: .loading)
        initial.selectedSearchCategories = [.image]
        initial.$preferences.withLock { $0.shouldShowHiddenFiles = showsHidden }
        let store = store(initial)
        await store.send(.fileSearchResponse(.success([hiddenPhoto]), term: "internet")) {
            $0.fileSearchResults = [hiddenPhoto]
            $0.searchPhase = .loaded
            $0.selectedSearchCategories = showsHidden ? [.image] : []
        }
    }

    struct KeptCase: Sendable {
        let paths: [String]
        let term: String
        let matches: [String]
        let heldItems: Bool
    }

    @Test(
        "Offline, every favorite's saved listing and kept folders answer the term, and say whether anything was held",
        arguments: [
            KeptCase(
                paths: [TestFolder.docs, TestFolder.bills],
                term: TestSearch.term,
                matches: [SampleName.vacationJPG, Constants.keptPlan],
                heldItems: true
            ),
            KeptCase(paths: [TestFolder.docs], term: Constants.noMatchTerm, matches: [], heldItems: true),
            KeptCase(paths: [TestFolder.bills], term: TestSearch.term, matches: [], heldItems: false),
            KeptCase(paths: [], term: TestSearch.term, matches: [], heldItems: false),
        ]
    )
    func keptMatches(_ testCase: KeptCase) {
        let cache = DirectoryCacheStore.inMemory()
        cache.write(
            serverURL: serverURL,
            path: TestFolder.docs,
            result: BrowseResult(
                items: [
                    BrowseFixtures.file(SampleName.vacationJPG, in: TestFolder.docs),
                    BrowseFixtures.folder(TestFolder.trips, in: TestFolder.docs),
                ],
                access: BrowseTestSupport.readOnlyAccess,
                path: TestFolder.docs
            ),
            etag: nil,
            fetchedAt: MockDate.date
        )
        let offline = OfflineFileStore.inMemory()
        offline.setPinnedRoots([OfflinePinnedRoot(path: TestPath.docsTrips, isDirectory: true)])
        offline.saveListing(CachedDirectory(
            path: TestPath.docsTrips,
            items: [BrowseFixtures.file(Constants.keptPlan, in: TestPath.docsTrips)],
            access: BrowseTestSupport.readOnlyAccess,
            fetchedAt: MockDate.date
        ))

        let kept = FavoriteSearchFeature.keptMatches(
            under: testCase.paths,
            term: SearchTerm(testCase.term),
            serverURL: serverURL,
            directoryCacheStore: cache,
            offlineFileStore: offline
        )

        #expect(kept.matches.map(\.name) == testCase.matches)
        #expect(kept.heldItems == testCase.heldItems)
    }

    @Test("A category toggles in and out, and Show All clears the pick")
    func categoryFilter() async {
        let store = store(state(results: [hit], phase: .loaded))
        await store.send(.searchCategoryToggled(.image)) { $0.selectedSearchCategories = [.image] }
        await store.send(.searchCategoryToggled(.video)) { $0.selectedSearchCategories = [.image, .video] }
        await store.send(.searchCategoryToggled(.image)) { $0.selectedSearchCategories = [.video] }
        await store.send(.searchFilterCleared) { $0.selectedSearchCategories = [] }
    }

    @Test("Results with nothing on the device find no ids, and no results clear them without a lookup")
    func onDeviceLookup() async {
        let store = store(state(results: [hit], phase: .loaded))
        await store.send(.computeSearchOnDevice)
        await store.receive(\.searchOnDeviceComputed)

        var cleared = state(results: nil, phase: .idle)
        cleared.searchOnDeviceIDs = ["x"]
        let empty = self.store(cleared)
        await empty.send(.computeSearchOnDevice) { $0.searchOnDeviceIDs = [] }
    }

    @Test("A computed set of on device ids replaces the old one")
    func onDeviceComputedReplaces() async {
        let store = store(state(results: [hit], phase: .loaded))
        await store.send(.searchOnDeviceComputed([hit.id])) { $0.searchOnDeviceIDs = [hit.id] }
        await store.send(.searchOnDeviceComputed([])) { $0.searchOnDeviceIDs = [] }
    }

    @Test("New favorite paths are kept for the next search and start none")
    func favoritesChangedKeepsThePaths() async {
        let store = store(state(results: [hit], phase: .loaded))
        await store.send(.favoritesChanged([TestFolder.docs, TestFolder.bills])) {
            $0.favoritePaths = [TestFolder.docs, TestFolder.bills]
        }
    }

    @Test("The delegate needs no handling in the child")
    func delegateIsInert() async {
        let store = store(state())
        await store.send(.delegate(.failed("x")))
    }
}
