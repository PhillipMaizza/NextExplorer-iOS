import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

extension BrowseFavoritesTests {
    @Test("A bulk favorite where some requests fail reports how many failed and still updates the rest")
    func bulkFavoriteWithFailuresReportsTheFailedCount() async {
        let works = BrowseFixtures.folder("Works")
        let broken = BrowseFixtures.folder("Broken")
        var state = favoritesLoadedState()
        state.items = [works, broken]
        state.isSelecting = true
        state.selectedItemIDs = [works.id, broken.id]
        let store = BrowseFixtures.store(state) {
            $0.filesClient.addFavorite = { _, path in
                if path == "Broken" {
                    throw FilesClientError.server(statusCode: 500)
                }
                return BrowseFixtures.favorite(path)
            }
        }

        await store.send(.bulkFavoriteButtonTapped) {
            $0.isBulkActionInFlight = true
        }
        await store.receive(\.bulkFavoriteResponse) {
            $0.isBulkActionInFlight = false
            $0.favoritePaths = ["Works"]
            $0.isSelecting = false
            $0.selectedItemIDs = []
            $0.fileActionErrorMessage = L10n.Browse.bulkFavoriteFailed(1, 2)
            $0.toast.raise(.warning(L10n.Browse.bulkFavoriteFailed(1, 2)))
        }
        await store.receive(.delegate(.tab(.favoritesChanged)))
    }

    @Test("Bulk favorite before the favorites have loaded does nothing")
    func bulkFavoriteBeforeFavoritesLoadedIsANoOp() async {
        var state = BrowseFixtures.state(items: [vacation])
        state.isSelecting = true
        state.selectedItemIDs = [vacation.id]
        let store = BrowseFixtures.store(state)

        await store.send(.bulkFavoriteButtonTapped)
    }

    @Test("A bulk favorite where every request fails changes nothing and reports them all")
    func aFullyFailedBulkFavoriteChangesNothingAndReportsAll() async {
        let first = BrowseFixtures.folder("A")
        let second = BrowseFixtures.folder("B")
        var state = favoritesLoadedState()
        state.items = [first, second]
        state.isSelecting = true
        state.selectedItemIDs = [first.id, second.id]
        let store = BrowseFixtures.store(state) {
            $0.filesClient.addFavorite = { _, _ in throw FilesClientError.offline }
        }

        await store.send(.bulkFavoriteButtonTapped) {
            $0.isBulkActionInFlight = true
        }
        await store.receive(\.bulkFavoriteResponse) {
            $0.isBulkActionInFlight = false
            $0.isSelecting = false
            $0.selectedItemIDs = []
            $0.fileActionErrorMessage = L10n.Browse.bulkFavoriteFailed(2, 2)
            $0.toast.raise(.warning(L10n.Browse.bulkFavoriteFailed(2, 2)))
        }
    }

    @Test("After a failed favorites fetch the next tap on a starred folder removes it instead of adding it again")
    func togglingAfterAFailedFavoritesFetchRemovesInsteadOfAdds() async {
        let removed = LockIsolated<[String]>([])
        let store = reloadingStore(favoritePaths: [TestFolder.vacation], hasLoadedFavorites: true) {
            $0.filesClient.removeFavorite = { _, path in removed.withValue { $0.append(path) } }
        }

        await reload(store)
        await store.send(.favoriteToggleButtonTapped(vacation)) {
            $0.togglingFavoritePaths = [TestFolder.vacation]
        }
        await store.receive(\.favoriteToggleResponse) {
            $0.togglingFavoritePaths = []
            $0.favoritePaths = []
        }
        await store.receive(.delegate(.tab(.favoritesChanged)))
        #expect(removed.value == [TestFolder.vacation])
    }

    @Test("When the first favorites fetch fails the stars stay disabled, so a starred folder is never added again")
    func aFailedFirstFavoritesFetchKeepsStarsDisabled() async {
        let store = reloadingStore(favoritePaths: [], hasLoadedFavorites: false)

        await reload(store)
        await store.send(.favoriteToggleButtonTapped(vacation))

        #expect(!store.state.hasLoadedFavorites)
    }
}
