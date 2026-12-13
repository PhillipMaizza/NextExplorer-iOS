import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseVersionsChangedTests {
    private func loadedStore(refreshed: FileItem, favorites: AsyncGate) -> TestStoreOf<BrowseFeature> {
        var state = BrowseFixtures.state(items: [BrowseFixtures.file(TestFile.capitalOldText)])
        state.phase = .loaded
        return BrowseFixtures.store(state) {
            $0.serveEmptyFolders()
            $0.serveListing([refreshed])
            $0.holdFavorites(favorites)
        }
    }

    private func expectReload(_ store: TestStoreOf<BrowseFeature>, refreshed: FileItem, favorites: AsyncGate) async {
        await store.receive(\.refreshButtonTapped) { $0.phase = .loading }
        await store.receive(\.itemsResponse.success) {
            $0.phase = .loaded
            $0.items = [refreshed]
            $0.access = BrowseTestSupport.readOnlyAccess
        }
        await store.receive(\.offline.availabilityRequested)
        await store.receive(.delegate(.listingAnswered(.ok)))
        await store.receive(\.offline.offlineAvailabilityComputed)
        favorites.open()
        await store.receive(\.favoritesResponse) { $0.hasLoadedFavorites = true }
    }

    @Test("A restore or delete in the inspector's versions reloads the listing")
    func inspectorVersionChangesReloadTheListing() async {
        let refreshed = BrowseFixtures.file(TestFile.capitalNewText)
        let favorites = AsyncGate()
        let store = loadedStore(refreshed: refreshed, favorites: favorites)

        await store.send(.inspectorVersions(.delegate(.filesChanged)))
        await expectReload(store, refreshed: refreshed, favorites: favorites)
    }

    #if os(iOS)
        @Test("A restore or delete in the info sheet's versions reloads the listing")
        func infoSheetVersionChangesReloadTheListing() async {
            let refreshed = BrowseFixtures.file(TestFile.capitalNewText)
            let favorites = AsyncGate()
            let store = loadedStore(refreshed: refreshed, favorites: favorites)

            await store.send(.infoSheetVersions(.delegate(.filesChanged)))
            await expectReload(store, refreshed: refreshed, favorites: favorites)
        }
    #endif
}
