import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

extension SearchOnDeviceTests {
    @Test("Favorites search without a connection answers from what the device saved and kept")
    func favoritesSearchOfflineAnswersFromTheDevice() async {
        let clock = TestClock()
        let cache = DirectoryCacheStore.inMemory()
        cache.write(
            serverURL: BrowseTestSupport.serverURL,
            path: TestFolder.docs,
            result: BrowseResult(
                items: [photo, trips],
                access: BrowseTestSupport.readOnlyAccess,
                path: TestFolder.docs
            ),
            etag: nil,
            fetchedAt: MockDate.date
        )
        var state = FavoritesFeature.State(serverURL: BrowseTestSupport.serverURL)
        state.favorites = [docsFavorite]
        let store = TestStore(initialState: state) {
            FavoritesFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.directoryCacheStore = cache
            $0.offlineFileStore = pinnedTrips()
            $0.filesClient.search = { _, _, _, _ in throw FilesClientError.offline }
        }

        await store.send(.search(.searchQueryChanged(TestSearch.term))) {
            $0.searchQuery = TestSearch.term
            $0.searchPhase = .loading
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.fileSearchResponse) {
            $0.fileSearchResults = [photoHit, planHit]
            $0.searchPhase = .loaded
        }
        await store.send(.search(.computeSearchOnDevice))
        await store.receive(\.search.searchOnDeviceComputed) {
            $0.searchOnDeviceIDs = [planHit.id]
        }
    }

    @Test("Favorites search without a connection and nothing saved still says it is offline")
    func favoritesSearchOfflineWithNothingSaved() async {
        let clock = TestClock()
        var state = FavoritesFeature.State(serverURL: BrowseTestSupport.serverURL)
        state.favorites = [docsFavorite]
        let store = TestStore(initialState: state) {
            FavoritesFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.directoryCacheStore = DirectoryCacheStore.inMemory()
            $0.offlineFileStore = .inMemory()
            $0.filesClient.search = { _, _, _, _ in throw FilesClientError.offline }
        }

        await store.send(.search(.searchQueryChanged(TestSearch.term))) {
            $0.searchQuery = TestSearch.term
            $0.searchPhase = .loading
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.fileSearchResponse) {
            $0.searchPhase = .failure(.offline)
        }
    }

    @Test("Favorites search without a connection over saved data that matches nothing answers with no results")
    func favoritesSearchOfflineWithSavedDataButNoMatch() async {
        let clock = TestClock()
        let cache = DirectoryCacheStore.inMemory()
        cache.write(
            serverURL: BrowseTestSupport.serverURL,
            path: TestFolder.docs,
            result: BrowseResult(items: [photo], access: BrowseTestSupport.readOnlyAccess, path: TestFolder.docs),
            etag: nil,
            fetchedAt: MockDate.date
        )
        var state = FavoritesFeature.State(serverURL: BrowseTestSupport.serverURL)
        state.favorites = [docsFavorite]
        let store = TestStore(initialState: state) {
            FavoritesFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.directoryCacheStore = cache
            $0.offlineFileStore = .inMemory()
            $0.filesClient.search = { _, _, _, _ in throw FilesClientError.offline }
        }

        await store.send(.search(.searchQueryChanged(Constants.noMatchTerm))) {
            $0.searchQuery = Constants.noMatchTerm
            $0.searchPhase = .loading
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.fileSearchResponse) {
            $0.fileSearchResults = []
            $0.searchPhase = .loaded
        }
    }

    @Test("A change in what is kept offline finds the on device results again")
    func favoritesRecomputesOnDeviceWhenAvailabilityChanges() async {
        var state = FavoritesFeature.State(serverURL: BrowseTestSupport.serverURL)
        state.searchQuery = TestSearch.term
        state.fileSearchResults = [photoHit, planHit]
        let store = TestStore(initialState: state) {
            FavoritesFeature()
        } withDependencies: {
            $0.offlineFileStore = pinnedTrips()
        }

        await store.send(.offlineAvailabilityChanged)
        await store.receive(\.search.computeSearchOnDevice)
        await store.receive(\.search.searchOnDeviceComputed) {
            $0.searchOnDeviceIDs = [planHit.id]
        }
    }

    @Test("Without search results a change in what is kept offline starts no lookup")
    func favoritesWithoutResultsStartsNoLookup() async {
        let store = TestStore(initialState: FavoritesFeature.State(serverURL: BrowseTestSupport.serverURL)) {
            FavoritesFeature()
        }

        await store.send(.offlineAvailabilityChanged)
    }
}
