import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

extension FavoritesSearchTests {
    @Test("A term typed before the favorites loaded searches them as soon as they land")
    func aTermTypedBeforeTheListLoadedSearchesItWhenItLands() async {
        let bills = makeFavorite(id: Constants.billsID, path: Constants.bills)
        let gate = AsyncGate()
        let queries = LockIsolated<[String]>([])
        let store = heldSearchStore(FavoritesFeature.State(serverURL: serverURL), gate: gate, queries: queries)

        await store.send(.search(.searchQueryChanged(Constants.term))) {
            $0.searchQuery = Constants.term
            $0.fileSearchResults = []
            $0.searchPhase = .loaded
        }
        await store.send(.favoritesResponse(.success([bills]))) {
            $0.phase = .loaded
            $0.favorites = [bills]
            $0.searchPhase = .loading
        }
        await store.receive(\.search.searchRetryTapped)
        #expect(store.state.isSearchPending)
        await store.receive(\.offlineAvailabilityComputed)
        gate.open()
        await store.receive(\.search.fileSearchResponse) {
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
        await store.receive(\.search.searchRetryTapped)
        #expect(store.state.fileSearchResults == [])
        #expect(store.state.isSearchPending)
        await store.receive(\.favoritesResponse.success) {
            $0.phase = .loaded
        }
        await store.receive(\.offlineAvailabilityComputed)
        gate.open()
        await store.receive(\.search.fileSearchResponse) {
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
            makeFavorite(id: Constants.photosID, path: SampleName.photos),
        ]
        state.phase = .loaded
        let queries = LockIsolated<[String]>([])
        let store = heldSearchStore(state, gate: AsyncGate(), queries: queries)

        await store.send(.search(.searchQueryChanged(Constants.shortTerm))) {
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
            makeFavorite(id: Constants.photosID, path: SampleName.photos),
        ]
        state.searchQuery = Constants.term
        let contains = SearchResultItem(
            name: Constants.photosInternet,
            path: SampleName.photos,
            kind: SearchResultItem.fileKind,
            isNameMatch: true
        )
        let content = SearchResultItem(
            name: TestFile.readmeText,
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

        await store.send(.search(.fileSearchResponse(.success([content, contains, hit]), term: Constants.term))) {
            $0.fileSearchResults = [hit, contains, content]
            $0.searchPhase = .loaded
        }
    }
}
