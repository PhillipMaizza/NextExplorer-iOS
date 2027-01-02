import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupport
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct FavoritesSelectionAndRemovalTests: FavoritesTestSupport {
    @Test
    func rapidRemoveDoubleTapFiresASingleRequest() async {
        let favorite = makeFavorite(id: "1", path: SampleName.documents)
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [favorite]
        state.syncSearchPaths()
        let gate = AsyncGate()
        let completions = LockIsolated(0)

        let store = TestStore(initialState: state) {
            FavoritesFeature()
        } withDependencies: {
            $0.filesClient.removeFavorite = { _, _ in
                try await gate.wait()
                completions.withValue { $0 += 1 }
            }
        }

        // The second tap is ignored while the first request runs, so only one is ever sent.
        await store.send(.removeButtonTapped(favorite)) { $0.removingIDs = [favorite.id] }
        await store.send(.removeButtonTapped(favorite))
        gate.open()
        await store.receive(\.removeResponse) {
            $0.removingIDs = []
            $0.favorites = []
        }
        await receiveRemoval(store, of: [favorite.path], leaving: [])

        #expect(completions.value == 1)
    }

    @Test("Offline, the selection can only be taken off the device")
    func offlineSelectionOnlyActsWhenEveryPickIsKept() {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [
            makeFavorite(id: "1", path: SampleName.documents),
            makeFavorite(id: "2", path: SampleName.photos),
        ]
        state.syncSearchPaths()
        state.selectedFavoriteIDs = ["1"]
        #expect(state.canActOnSelection)

        state.dataSource = .cached(fetchedAt: MockDate.date)
        #expect(!state.canActOnSelection)

        state.offlineFavoriteIDs = ["1"]
        #expect(state.canActOnSelection)

        state.selectedFavoriteIDs = ["1", "2"]
        #expect(!state.canActOnSelection)
    }

    private func selectingStore() -> TestStoreOf<FavoritesFeature> {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [
            makeFavorite(id: "1", path: SampleName.documents),
            makeFavorite(id: "2", path: SampleName.photos),
        ]
        state.syncSearchPaths()
        state.isSelecting = true
        state.selectedFavoriteIDs = ["1", "2"]
        return TestStore(initialState: state) {
            FavoritesFeature()
        } withDependencies: {
            $0.continuousClock = TestClock()
            $0.filesClient.search = { _, _, _, _ in [] }
        }
    }

    @Test("A search that filters the favorites drops the hidden ones from the selection")
    func searchDropsHiddenFavoritesFromTheSelection() async {
        let store = selectingStore()

        await store.send(.search(.searchQueryChanged("P"))) {
            $0.search.searchQuery = "P"
            $0.selectedFavoriteIDs = ["2"]
        }
    }

    @Test("While file results replace the favorites, none is selected and Select All picks none")
    func fileResultsLeaveNoFavoriteSelected() async {
        let store = selectingStore()

        await store.send(.search(.searchQueryChanged(SampleName.photos))) {
            $0.search.searchQuery = SampleName.photos
            $0.search.searchPhase = .loading
            $0.selectedFavoriteIDs = []
        }
        await store.send(.selectAllButtonTapped)
        await store.send(.search(.searchQueryChanged(""))) {
            $0.search.searchQuery = ""
            $0.search.searchPhase = .idle
        }
    }

    @Test
    func selectModeTogglesAndClearsSelection() async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.selectedFavoriteIDs = ["1"]

        let store = TestStore(initialState: state) {
            FavoritesFeature()
        }

        await store.send(.selectModeToggled) {
            $0.isSelecting = true
            $0.selectedFavoriteIDs = []
        }
    }

    @Test
    func itemSelectionToggledAddsThenRemovesTheSameID() async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.isSelecting = true

        let store = TestStore(initialState: state) {
            FavoritesFeature()
        }

        await store.send(.itemSelectionToggled("1")) {
            $0.selectedFavoriteIDs = ["1"]
        }
        await store.send(.itemSelectionToggled("1")) {
            $0.selectedFavoriteIDs = []
        }
    }

    @Test
    func selectAllAndDeselectAllTapped() async {
        let a = makeFavorite(id: "1", path: "A")
        let b = makeFavorite(id: "2", path: "B")
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [a, b]
        state.syncSearchPaths()
        state.isSelecting = true

        let store = TestStore(initialState: state) {
            FavoritesFeature()
        }

        await store.send(.selectAllButtonTapped) {
            $0.selectedFavoriteIDs = ["1", "2"]
        }
        await store.send(.deselectAllButtonTapped) {
            $0.selectedFavoriteIDs = []
        }
    }

    @Test
    func bulkRemoveConfirmedRemovesEverySelectedFavorite() async {
        let a = makeFavorite(id: "1", path: "A")
        let b = makeFavorite(id: "2", path: "B")
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [a, b]
        state.syncSearchPaths()
        state.isSelecting = true
        state.selectedFavoriteIDs = ["1", "2"]

        let store = TestStore(initialState: state) {
            FavoritesFeature()
        } withDependencies: {
            $0.filesClient.removeFavorite = { _, _ in }
        }

        await store.send(.bulkRemoveButtonTapped) {
            $0.bulkRemovePhase = .confirming
        }
        await store.send(.bulkRemoveConfirmed) {
            $0.bulkRemovePhase = .running
        }
        await store.receive(\.bulkRemoveResponse) {
            $0.bulkRemovePhase = .idle
            $0.favorites = []
            $0.isSelecting = false
            $0.selectedFavoriteIDs = []
        }
        await receiveRemoval(store, of: [a.path, b.path], leaving: [])
    }

    @Test
    func bulkRemoveTappedWithNoSelectionDoesNothing() async {
        let store = TestStore(initialState: FavoritesFeature.State(serverURL: serverURL)) {
            FavoritesFeature()
        }

        await store.send(.bulkRemoveButtonTapped)
    }
}
