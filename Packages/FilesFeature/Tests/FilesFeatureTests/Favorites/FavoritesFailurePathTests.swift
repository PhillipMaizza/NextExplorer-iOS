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

    @Test("A failed load with nothing on screen shows the failure page")
    func aFailedFirstLoadShowsTheFailure() async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.phase = .loading
        let store = TestStore(initialState: state) { FavoritesFeature() }

        await store.send(.favoritesResponse(.failure(error))) { $0.phase = .failure(error) }
    }

    @Test("A failed refresh keeps the rows on screen and reports the error as a message")
    func aFailedRefreshKeepsTheRows() async {
        let existing = makeFavorite(id: "1", path: TestFolder.old)
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.phase = .loading
        state.favorites = [existing]
        let store = TestStore(initialState: state) { FavoritesFeature() }

        await store.send(.favoritesResponse(.failure(error))) {
            $0.phase = .loaded
            $0.actionErrorMessage = error.message(titled: L10n.Error.refreshFailed)
        }
        #expect(store.state.favorites == [existing])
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
