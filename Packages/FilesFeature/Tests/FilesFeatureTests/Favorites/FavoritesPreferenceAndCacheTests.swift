import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct FavoritesPreferenceAndCacheTests: FavoritesTestSupport {
    @Test("Turning a view preference on is shown at once and saved to the server")
    func aPreferenceToggleIsSharedAndSaved() async {
        let saved = LockIsolated<[String]>([])
        let store = TestStore(initialState: FavoritesFeature.State(serverURL: serverURL)) {
            FavoritesFeature()
        } withDependencies: {
            $0.filesClient
                .updatePreference = { _, key, value in saved.withValue { $0.append("\(key.rawValue)=\(value)") } }
        }

        await store.send(.preferenceToggled(.showHiddenFiles, true)) { state in
            state.$preferences.withLock { $0[.showHiddenFiles] = true }
        }
        await store.finish()

        #expect(saved.value == ["showHiddenFiles=true"])
    }

    @Test("Cancelling the remove confirmation goes back to idle and removes nothing")
    func cancellingTheBulkRemoveConfirmation() async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.bulkRemovePhase = .confirming
        let store = TestStore(initialState: state) { FavoritesFeature() }

        await store.send(.bulkRemoveCancelled) { $0.bulkRemovePhase = .idle }
    }

    @Test("Cached favorites paint the list while the first load is still running")
    func cachedFavoritesFillAnEmptyLoadingList() async {
        let cached = makeFavorite(id: "1", path: "Cached")
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.phase = .loading
        let store = TestStore(initialState: state) { FavoritesFeature() }

        await store.send(.cachedFavoritesPainted([cached])) { $0.favorites = [cached] }
        await receiveSearchPaths(store, [cached])
    }

    @Test("Cached favorites never replace a list that already has rows or finished loading", arguments: [
        DataPhase.loaded,
        .loading,
    ])
    func cachedFavoritesAreIgnoredOnceThereIsData(phase: DataPhase) async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.phase = phase
        if phase == .loading {
            state.favorites = [makeFavorite(id: "1", path: "Live")]
        }
        let store = TestStore(initialState: state) { FavoritesFeature() }

        await store.send(.cachedFavoritesPainted([makeFavorite(id: "2", path: "Cached")]))
    }
}
