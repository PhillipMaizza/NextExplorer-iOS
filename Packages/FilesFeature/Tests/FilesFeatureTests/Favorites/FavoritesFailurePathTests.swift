import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct FavoritesFailurePathTests: FavoritesTestSupport {
    private let error = FilesClientError.server(statusCode: 500)

    @Test("A failed refresh keeps the rows on screen and reports the error as a message")
    func aFailedRefreshKeepsTheRows() async {
        let existing = makeFavorite(id: "1", path: TestFolder.old)
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.phase = .loading
        state.favorites = [existing]
        let store = TestStore(initialState: state) { FavoritesFeature() }

        await store.send(.favoritesResponse(.failure(error))) {
            $0.phase = .loaded
            $0.refreshFailure = $0.refreshFailure.next(error)
        }
        #expect(store.state.favorites == [existing])
    }

    @Test("A saved copy takes the place of the failed refresh")
    func aSavedCopyReplacesTheFailure() async {
        let existing = makeFavorite(id: "1", path: TestFolder.old)
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.phase = .loaded
        state.favorites = [existing]
        state.refreshFailure = state.refreshFailure.next(error)
        let store = TestStore(initialState: state) { FavoritesFeature() }

        await store.send(.offlineFavoritesResolved(cached: [existing], fetchedAt: MockDate.date, error: .offline)) {
            $0.dataSource = .cached(fetchedAt: MockDate.date)
            $0.refreshFailure = nil
        }
        await store.receive(\.search.favoritesChanged) { $0.search.favoritePaths = [existing.path] }
        await store.receive(\.offlineAvailabilityComputed)
    }

    @Test("A failed removal puts the row back to normal and reports the error")
    func aFailedRemovalReportsTheError() async {
        let existing = makeFavorite(id: "1", path: TestFolder.old)
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [existing]
        state.removingIDs = [existing.id]
        let store = TestStore(initialState: state) { FavoritesFeature() }

        await store.send(.removeResponse(existing.id, .failure(error))) {
            $0.removingIDs = []
            $0.actionErrorMessage = error.message(titled: L10n.Error.favoriteFailed)
        }
        #expect(store.state.favorites == [existing])
    }
}
