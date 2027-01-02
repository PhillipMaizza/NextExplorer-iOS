import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct RemovedFavoriteStarTests: MainTabTestSupport {
    private nonisolated static let favorite = Favorite(
        id: "1", path: SampleName.photos, label: nil, icon: TestValue.starIcon, color: nil, position: 0,
        createdAt: MockDate.date,
        updatedAt: MockDate.date
    )

    @Test("A folder taken out of the Favorites tab loses its star in every Browse screen", arguments: [
        FavoritesFeature.Action.removeResponse(favorite.id, .success(true)),
        .bulkRemoveResponse(removedPaths: [favorite.path], attempted: 1),
    ])
    func removalClearsTheStars(action: FavoritesFeature.Action) async {
        var state = makeState()
        state.favorites.favorites = [Self.favorite]
        let starred: Set<String> = [Self.favorite.path, TestFolder.docs]
        state.browse.root.favoritePaths = starred
        state.sharedBrowse.root.favoritePaths = starred
        var folder = BrowseFixtures.state(TestFolder.docs)
        folder.favoritePaths = starred
        state.browse.path.append(folder)
        state.favorites.stack.path.append(folder)
        state.downloads.stack.path.append(folder)
        let folderID = state.browse.path.ids[0]
        let favoritesID = state.favorites.stack.path.ids[0]
        let downloadsID = state.downloads.stack.path.ids[0]
        let store = makeStore(state)

        await store.send(.favorites(action)) { $0.favorites.favorites = [] }
        await store.receive(\.favorites.delegate)
        await store.receive(\.browse.favoritesRemoved)
        await store.receive(\.sharedBrowse.favoritesRemoved)
        await store.receive(\.favorites.stack.favoritesRemoved)
        await store.receive(\.downloads.stack.favoritesRemoved)
        await store.receive(\.browse.root.favoritesRemoved) {
            $0.browse.root.favoritePaths = [TestFolder.docs]
        }
        await store.receive(\.browse.path[id: folderID].favoritesRemoved) {
            $0.browse.path[id: folderID]?.favoritePaths = [TestFolder.docs]
        }
        await store.receive(\.sharedBrowse.root.favoritesRemoved) {
            $0.sharedBrowse.root.favoritePaths = [TestFolder.docs]
        }
        await store.receive(\.favorites.stack.path[id: favoritesID].favoritesRemoved) {
            $0.favorites.stack.path[id: favoritesID]?.favoritePaths = [TestFolder.docs]
        }
        await store.receive(\.downloads.stack.path[id: downloadsID].favoritesRemoved) {
            $0.downloads.stack.path[id: downloadsID]?.favoritePaths = [TestFolder.docs]
        }
    }
}
