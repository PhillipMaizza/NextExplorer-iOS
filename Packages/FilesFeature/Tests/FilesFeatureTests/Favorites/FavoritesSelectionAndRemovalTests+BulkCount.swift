import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

extension FavoritesSelectionAndRemovalTests {
    @Test
    func aSelectionChangedWhileRemovingDoesNotChangeTheCountInThePartialMessage() async {
        let a = makeFavorite(id: "1", path: "A")
        let b = makeFavorite(id: "2", path: "B")
        let c = makeFavorite(id: "3", path: "C")
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [a, b, c]
        state.syncSearchPaths()
        state.isSelecting = true
        state.selectedFavoriteIDs = ["1", "2"]
        state.bulkRemovePhase = .confirming
        let gate = AsyncGate()

        let store = TestStore(initialState: state) {
            FavoritesFeature()
        } withDependencies: {
            $0.filesClient.removeFavorite = { _, path in
                try await gate.wait()
                if path == "B" {
                    throw FilesClientError.offline
                }
            }
        }

        await store.send(.bulkRemoveConfirmed) { $0.bulkRemovePhase = .running }
        await store.send(.itemSelectionToggled("3")) { $0.selectedFavoriteIDs = ["1", "2", "3"] }
        gate.open()
        await store.receive(\.bulkRemoveResponse) {
            $0.bulkRemovePhase = .idle
            $0.favorites = [b, c]
            $0.actionErrorMessage = L10n.Favorites.removeFailedCount(1)
            $0.isSelecting = false
            $0.selectedFavoriteIDs = []
        }
        await receiveRemoval(store, of: [a.path], leaving: [b, c])
    }

    @Test("While the picked favorites are being removed, asking and confirming again send nothing")
    func aRunningBulkRemoveIsNotStartedTwice() async {
        let favorite = makeFavorite(id: "1", path: "A")
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [favorite]
        state.syncSearchPaths()
        state.isSelecting = true
        state.selectedFavoriteIDs = [favorite.id]
        state.bulkRemovePhase = .confirming
        let gate = AsyncGate()
        let removed = LockIsolated<[String]>([])

        let store = TestStore(initialState: state) {
            FavoritesFeature()
        } withDependencies: {
            $0.filesClient.removeFavorite = { _, path in
                removed.withValue { $0.append(path) }
                try await gate.wait()
            }
        }

        await store.send(.bulkRemoveConfirmed) { $0.bulkRemovePhase = .running }
        await store.send(.bulkRemoveConfirmed)
        await store.send(.bulkRemoveButtonTapped)
        gate.open()
        await store.receive(\.bulkRemoveResponse) {
            $0.bulkRemovePhase = .idle
            $0.favorites = []
            $0.isSelecting = false
            $0.selectedFavoriteIDs = []
        }
        await receiveRemoval(store, of: [favorite.path], leaving: [])

        #expect(removed.value == [favorite.path])
    }
}
