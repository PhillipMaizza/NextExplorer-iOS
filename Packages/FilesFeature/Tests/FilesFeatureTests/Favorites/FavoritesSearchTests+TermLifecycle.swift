import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FolderPickerFeature
import Foundation
import Localization
import Testing
import TestUtils

extension FavoritesSearchTests {
    @Test("A term typed before the favorites loaded searches them as soon as they land")
    func aTermTypedBeforeTheListLoadedSearchesItWhenItLands() async {
        let bills = makeFavorite(id: Constants.billsID, path: TestFolder.bills)
        let gate = AsyncGate()
        let queries = LockIsolated<[String]>([])
        let store = heldSearchStore(FavoritesFeature.State(serverURL: serverURL), gate: gate, queries: queries)

        await store.send(.search(.searchQueryChanged(Constants.term))) {
            $0.search.searchQuery = Constants.term
            $0.search.fileSearchResults = []
            $0.search.searchPhase = .loaded
        }
        await store.send(.favoritesResponse(.success([bills]))) {
            $0.phase = .loaded
            $0.favorites = [bills]
        }
        await receiveSearchPaths(store, [bills])
        await store.receive(\.search.searchRetryButtonTapped) { $0.search.searchPhase = .loading }
        #expect(store.state.isSearchPending)
        await store.receive(\.offlineAvailabilityComputed)
        gate.open()
        await store.receive(\.search.fileSearchResponse) {
            $0.search.fileSearchResults = [hit]
            $0.search.searchPhase = .loaded
        }
        #expect(!store.state.isSearchPending)
        #expect(queries.value == [Constants.term])
    }

    @Test("The same favorites fetched again leave the results alone and ask nothing")
    func theSameFavoritesAgainLeaveTheResultsAlone() async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [makeFavorite(id: Constants.billsID, path: TestFolder.bills)]
        state.syncSearchPaths()
        state.phase = .loaded
        state.search.searchQuery = Constants.term
        state.search.fileSearchResults = [hit]
        state.search.searchPhase = .loaded
        let queries = LockIsolated<[String]>([])
        let store = heldSearchStore(state, gate: AsyncGate(), queries: queries)

        await store.send(.favoritesResponse(.success([makeFavorite(id: Constants.billsID, path: TestFolder.bills)])))
        await store.receive(\.offlineAvailabilityComputed)
        #expect(queries.value.isEmpty)
    }

    @Test("Refreshing while searching searches again at once and keeps the results on screen meanwhile")
    func refreshingWhileSearchingSearchesAgain() async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [makeFavorite(id: Constants.billsID, path: TestFolder.bills)]
        state.syncSearchPaths()
        state.phase = .loaded
        state.search.searchQuery = Constants.term
        state.search.fileSearchResults = []
        state.search.searchPhase = .loaded
        let gate = AsyncGate()
        let queries = LockIsolated<[String]>([])
        let store = heldSearchStore(state, gate: gate, queries: queries)

        await store.send(.refreshButtonTapped) {
            $0.phase = .loading
        }
        await store.receive(\.search.searchRetryButtonTapped) { $0.search.searchPhase = .loading }
        #expect(store.state.search.fileSearchResults == [])
        #expect(store.state.isSearchPending)
        await store.receive(\.favoritesResponse.success) {
            $0.phase = .loaded
        }
        await store.receive(\.offlineAvailabilityComputed)
        gate.open()
        await store.receive(\.search.fileSearchResponse) {
            $0.search.fileSearchResults = [hit]
            $0.search.searchPhase = .loaded
        }
        #expect(!store.state.isSearchPending)
        #expect(queries.value == [Constants.term])
    }

    @Test("A term too short to search filters the favorites by name, asks nothing and shows no skeleton")
    func aShortTermFiltersTheFavoritesByName() async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [
            makeFavorite(id: Constants.billsID, path: TestFolder.bills),
            makeFavorite(id: Constants.photosID, path: SampleName.photos),
        ]
        state.syncSearchPaths()
        state.phase = .loaded
        let queries = LockIsolated<[String]>([])
        let store = heldSearchStore(state, gate: AsyncGate(), queries: queries)

        await store.send(.search(.searchQueryChanged(Constants.shortTerm))) {
            $0.search.searchQuery = Constants.shortTerm
        }

        #expect(!store.state.isSearching)
        #expect(store.state.isSearchTermTooShort)
        #expect(store.state.displayedFavorites.map(\.path) == [TestFolder.bills])
        #expect(!store.state.hasNoMatchingFavorites)
        #expect(queries.value.isEmpty)
    }

    @Test("A short term no favorite holds says so instead of showing an empty list")
    func aShortTermMatchingNothingSaysSo() {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [makeFavorite(id: Constants.billsID, path: TestFolder.bills)]
        state.syncSearchPaths()
        state.search.searchQuery = Constants.unmatchedShortTerm

        #expect(state.hasNoMatchingFavorites)
        #expect(state.noResultsMessage.hasSuffix(" \(SearchHint.tooShort)"))
        state.search.searchQuery = Constants.term
        #expect(!state.hasNoMatchingFavorites)
        #expect(state.noResultsMessage == L10n.EmptyState.noSearchMatches(Constants.term))
        #expect(state.isSearching)
    }

    @Test("Show in Enclosing Folder pushes the folder that holds the result and keeps the search under it")
    func showInEnclosingFolderPushesTheFolderAndKeepsTheSearch() async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [makeFavorite(id: Constants.billsID, path: TestFolder.bills)]
        state.syncSearchPaths()
        state.search.searchQuery = Constants.term
        state.search.fileSearchResults = [hit]
        state.search.searchPhase = .loaded
        let store = TestStore(initialState: state) {
            FavoritesFeature()
        }

        var folder = BrowseFeature.State(serverURL: serverURL, directoryPath: TestFolder.bills, title: TestFolder.bills)
        folder.reveal = .select(hit.id)
        await store.send(.searchResultEnclosingFolderButtonTapped(hit))
        await store.receive(\.stack.folderPushedAndRevealed) {
            $0.stack.path[id: 0] = folder
        }
        #expect(store.state.search.searchQuery == Constants.term)
        #expect(store.state.search.fileSearchResults == [hit])
    }

    @Test("The favorites' answers merge in the server's order, closest name first and contents last")
    func mergedAnswersFollowTheServersOrder() async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [
            makeFavorite(id: Constants.billsID, path: TestFolder.bills),
            makeFavorite(id: Constants.photosID, path: SampleName.photos),
        ]
        state.syncSearchPaths()
        state.search.searchQuery = Constants.term
        let contains = SearchResultItem(
            name: Constants.photosInternet,
            path: SampleName.photos,
            kind: SearchResultItem.fileKind,
            isNameMatch: true
        )
        let content = SearchResultItem(
            name: TestFile.readmeText,
            path: TestFolder.bills,
            kind: SearchResultItem.fileKind,
            matchLine: Constants.term,
            matchLineNumber: 1,
            isNameMatch: false,
            isContentMatch: true
        )
        let store = TestStore(initialState: state) {
            FavoritesFeature()
        }

        await store.send(.search(.fileSearchResponse(.success([content, contains, hit]), term: Constants.term))) {
            $0.search.fileSearchResults = [hit, contains, content]
            $0.search.searchPhase = .loaded
        }
    }
}
