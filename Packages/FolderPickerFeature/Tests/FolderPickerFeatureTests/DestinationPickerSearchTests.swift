import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FolderPickerFeature
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct DestinationPickerSearchTests: DestinationPickerTestHelpers {
    @Test
    func searchRunsRecursivelyScopedToCurrentFolderAndClearsOnDrillDown() async {
        let clock = TestClock()
        let searchScope = LockIsolated<String?>(nil)
        let mediaFolders = [folder(SampleName.photos, path: SampleName.media)]
        let store = mediaBrowsingStore(clock: clock, searchScope: searchScope)

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.foldersResponse.success) { finishLoad(&$0, folders: mediaFolders) }
        await store.receive(\.recentsResponse)
        await store.receive(\.locationsResponse) { $0.locations = mediaFolders }

        await store.send(.searchQueryChanged("sum")) {
            $0.searchQuery = "sum"
            $0.searchPhase = .loading
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.searchResultsResponse) {
            $0.searchPhase = .loaded
            $0.searchResults = [summerFolderResult(path: TestPath.mediaPhotos2024)]
        }
        #expect(searchScope.value == SampleName.media)

        await store.send(.searchResultButtonTapped(summerFolderResult(path: TestPath.mediaPhotos2024))) {
            $0.searchQuery = ""
            $0.searchResults = []
            $0.searchPhase = .idle
            startLoading(&$0, at: "Media/Photos/2024/Summer", history: [SampleName.media])
        }
        await store.receive(\.foldersResponse.success) { finishLoad(&$0, folders: mediaFolders) }
    }

    private func mediaBrowsingStore(
        clock: TestClock<Duration>,
        searchScope: LockIsolated<String?>
    ) -> TestStoreOf<DestinationPickerFeature> {
        TestStore(
            initialState: DestinationPickerFeature.State(
                serverURL: serverURL,
                items: [file(TestFile.aText, path: SampleName.media)]
            )
        ) {
            DestinationPickerFeature()
        } withDependencies: {
            $0.filesClient.serverFeatures = { _ in ServerFeatures() }
            $0.filesClient.recentDestinations = { _ in [] }
            $0.continuousClock = clock
            $0.filesClient.browse = { _, _ in
                BrowseResult(
                    items: [folder(SampleName.photos, path: SampleName.media)],
                    access: access(),
                    path: SampleName.media
                )
            }
            $0.filesClient.search = { _, path, _, _ in
                searchScope.setValue(path)
                return [
                    summerFolderResult(path: TestPath.mediaPhotos2024),
                    SearchResultItem(name: SampleName.notesText, path: TestPath.mediaPhotos, kind: TestKind.text),
                ]
            }
        }
    }

    private func searchingStore(
        clock: TestClock<Duration>,
        queries: LockIsolated<[String]>
    ) -> TestStoreOf<DestinationPickerFeature> {
        TestStore(
            initialState: DestinationPickerFeature.State(
                serverURL: serverURL,
                items: [file(TestFile.aText, path: SampleName.media)]
            )
        ) {
            DestinationPickerFeature()
        } withDependencies: {
            $0.filesClient.serverFeatures = { _ in ServerFeatures() }
            $0.filesClient.recentDestinations = { _ in [] }
            $0.continuousClock = clock
            $0.filesClient.search = { _, _, query, _ in
                queries.withValue { $0.append(query) }
                return [summerFolderResult(path: SampleName.media)]
            }
        }
    }

    @Test("Typing waits 350 ms before searching folders, and not a moment less")
    func searchWaitsOutTheDebounceExactly() async {
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = searchingStore(clock: clock, queries: queries)

        await store.send(.searchQueryChanged(PickerConstants.searchTerm)) {
            $0.searchQuery = PickerConstants.searchTerm
            $0.searchPhase = .loading
        }
        await clock.advance(by: TestSearchTiming.justBeforeDebounce)
        #expect(queries.value.isEmpty)

        await clock.advance(by: TestSearchTiming.lastMoment)
        await store.receive(\.searchResultsResponse) {
            $0.searchPhase = .loaded
            $0.searchResults = [summerFolderResult(path: SampleName.media)]
        }
        #expect(queries.value == [PickerConstants.searchTerm])
    }

    @Test("A typed space leaves the server's term unchanged, so the pending search keeps its wait")
    func aTypedSpaceKeepsThePendingSearch() async {
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = searchingStore(clock: clock, queries: queries)

        await store.send(.searchQueryChanged(PickerConstants.searchTerm)) {
            $0.searchQuery = PickerConstants.searchTerm
            $0.searchPhase = .loading
        }
        await clock.advance(by: TestSearchTiming.partOfDebounce)
        await store.send(.searchQueryChanged(PickerConstants.searchTermWithSpace)) {
            $0.searchQuery = PickerConstants.searchTermWithSpace
        }
        await clock.advance(by: TestSearchTiming.restOfDebounce)
        await store.receive(\.searchResultsResponse) {
            $0.searchPhase = .loaded
            $0.searchResults = [summerFolderResult(path: SampleName.media)]
        }
        #expect(queries.value == [PickerConstants.searchTerm])
    }

    @Test("A term too short to search filters this level's folders by name instead of a blank search")
    func aShortTermFiltersTheFoldersByName() async {
        var state = DestinationPickerFeature.State(
            serverURL: serverURL,
            items: [file(TestFile.aText, path: SampleName.media)]
        )
        finishLoad(
            &state,
            folders: [
                folder(SampleName.photos, path: SampleName.media),
                folder(TestFolder.work, path: SampleName.media),
            ]
        )
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = TestStore(initialState: state) {
            DestinationPickerFeature()
        } withDependencies: {
            $0.filesClient.serverFeatures = { _ in ServerFeatures() }
            $0.continuousClock = clock
            $0.filesClient.search = { _, _, query, _ in
                queries.withValue { $0.append(query) }
                return []
            }
        }

        await store.send(.searchQueryChanged(shortSearchTerm)) {
            $0.searchQuery = shortSearchTerm
        }
        await clock.advance(by: FilesClient.searchDebounce)

        #expect(!store.state.showsSearchResults)
        #expect(store.state.isSearchTermTooShort)
        #expect(store.state.displayedFolders.map(\.name) == [SampleName.photos])
        #expect(queries.value.isEmpty)
    }

    @Test("An empty or blank term lists every folder, a searchable one shows the search instead")
    func theListingFollowsTheTerm() {
        var state = DestinationPickerFeature.State(serverURL: serverURL, items: [])
        finishLoad(&state, folders: [folder(SampleName.photos), folder(TestFolder.work)])

        state.searchQuery = TestValue.blank
        #expect(state.displayedFolders.count == 2)
        #expect(!state.showsSearchResults)
        #expect(!state.isSearchTermTooShort)

        state.searchQuery = PickerConstants.searchTerm
        #expect(state.showsSearchResults)
        #expect(!state.isSearchTermTooShort)
    }

    @Test("Only a search running over results already on screen is a refine; with none the list is the spinner")
    func aRefineNeedsResultsOnScreen() {
        var state = DestinationPickerFeature.State(serverURL: URL(string: TestHost.exampleURLString)!, items: [])
        state.searchQuery = PickerConstants.searchTerm
        state.searchPhase = .loading
        #expect(!state.isRefiningSearch)
        state.searchResults = []
        #expect(!state.isRefiningSearch)
        state.searchResults = [summerFolderResult(path: SampleName.media)]
        #expect(state.isRefiningSearch)
        state.searchPhase = .loaded
        #expect(!state.isRefiningSearch)
    }

    @Test("A failed folder search says so instead of showing no matches")
    func aFailedSearchIsAnError() async {
        var state = DestinationPickerFeature.State(serverURL: URL(string: TestHost.exampleURLString)!, items: [])
        state.searchQuery = PickerConstants.searchTerm
        state.searchPhase = .loading
        let store = TestStore(initialState: state) { DestinationPickerFeature() }

        await store.send(.searchResultsResponse(.failure(.server(statusCode: 500)), term: PickerConstants.searchTerm)) {
            $0.searchPhase = .failed(L10n.Browse.searchFailed)
        }
        await store.send(.searchResultsResponse(.failure(.sessionExpired), term: PickerConstants.searchTerm)) {
            $0.searchPhase = .failed(L10n.Error.sessionExpired)
        }
    }

    @Test("Retry after a failed search asks for the same term again, and leaves the folders alone")
    func retryAsksForTheSameTerm() async {
        var state = DestinationPickerFeature.State(serverURL: TestHost.serverURL, items: [])
        state.phase = .loaded
        state.searchQuery = PickerConstants.searchTerm
        state.searchPhase = .failed(L10n.Browse.searchFailed)
        let store = TestStore(initialState: state) {
            DestinationPickerFeature()
        } withDependencies: {
            $0.filesClient.search = { _, _, term, _ in
                #expect(term == PickerConstants.searchTerm)
                return SearchPage(items: [])
            }
        }

        await store.send(.retryButtonTapped) { $0.searchPhase = .loading }
        await store.receive(\.searchResultsResponse) { $0.searchPhase = .loaded }
    }

    @Test("An earlier term's answer landing late is dropped and the typed term is asked at once")
    func anEarlierTermsLateAnswerIsDroppedAndTheTypedTermAskedAgain() async {
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = searchingStore(clock: clock, queries: queries)

        await store.send(.searchQueryChanged(PickerConstants.longerSearchTerm)) {
            $0.searchQuery = PickerConstants.longerSearchTerm
            $0.searchPhase = .loading
        }
        await store.send(.searchResultsResponse(.success([]), term: PickerConstants.searchTerm))
        await store.receive(\.searchResultsResponse) {
            $0.searchPhase = .loaded
            $0.searchResults = [summerFolderResult(path: SampleName.media)]
        }
        #expect(queries.value == [PickerConstants.longerSearchTerm], "asked without waiting out the debounce")
    }

    @Test("A folder search asks for the widest answer, since files fill it too")
    func aFolderSearchAsksForTheWidestAnswer() async {
        let limits = LockIsolated<[Int?]>([])
        var state = DestinationPickerFeature.State(
            serverURL: serverURL,
            items: [file(TestFile.aText, path: TestFolder.inbox)]
        )
        state.phase = .loaded
        let store = TestStore(initialState: state) { DestinationPickerFeature() } withDependencies: {
            $0.continuousClock = RecordingClock()
            $0.filesClient.search = { _, _, _, limit in
                limits.withValue { $0.append(limit) }
                return []
            }
        }

        await store.send(.searchQueryChanged(TestSearch.term)) {
            $0.searchQuery = TestSearch.term
            $0.searchPhase = .loading
        }
        await store.receive(\.searchResultsResponse) { $0.searchPhase = .loaded }
        #expect(limits.value == [DestinationPickerFeature.Constants.folderSearchLimit])
    }
}
