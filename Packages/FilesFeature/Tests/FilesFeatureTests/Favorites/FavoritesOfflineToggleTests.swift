import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSettings
import Foundation
import Testing
import TestUtils

/// The Available Offline toggle on a favorite folder.
@Suite(.isolatedDependencies)
@MainActor
struct FavoritesOfflineToggleTests: FavoritesTestSupport {
    private var pinnedFolder: FileItem {
        FileItem(
            name: TestFolder.reports,
            path: TestFolder.docs,
            dateModified: MockDate.date,
            size: 0,
            kind: FileItem.directoryKind
        )
    }

    private func store(_ configure: (inout FavoritesFeature.State) -> Void = { _ in
    }) -> TestStoreOf<FavoritesFeature> {
        var state = FavoritesFeature.State(serverURL: serverURL)
        configure(&state)
        state.syncSearchPaths()
        return TestStore(initialState: state) { FavoritesFeature() }
    }

    @Test
    func togglingAFavoriteThatIsNotOfflinePinsItsFolder() async {
        let favorite = makeFavorite(id: "A", path: TestPath.docsReports)
        let store = store()

        await store.send(.offlineToggleButtonTapped(favorite)) {
            $0.offlineFavoriteIDs = ["A"]
            $0.offlinePinnedFavoriteIDs = ["A"]
        }
        await store.receive(.delegate(.tab(.offlinePinRequested([pinnedFolder]))))
    }

    @Test
    func togglingAPinnedFavoriteAsksThenUnpinsOnConfirm() async {
        let favorite = makeFavorite(id: "A", path: TestPath.docsReports)
        let store = store {
            $0.favorites = [favorite]
            $0.offlineFavoriteIDs = ["A"]
            $0.offlinePinnedFavoriteIDs = ["A"]
        }
        let request = OfflineRemovalRequest(paths: [TestPath.docsReports], names: [favorite.displayName])

        await store.send(.offlineToggleButtonTapped(favorite)) { $0.offlineRemoval = request }
        await store.send(.offlineRemovalCancelled) { $0.offlineRemoval = nil }
        await store.send(.offlineToggleButtonTapped(favorite)) { $0.offlineRemoval = request }
        await store.send(.offlineRemovalConfirmed) {
            $0.offlineRemoval = nil
            $0.offlineFavoriteIDs = []
            $0.offlinePinnedFavoriteIDs = []
        }
        await store.receive(.delegate(.tab(.offlineUnpinRequested(path: TestPath.docsReports))))
    }

    @Test("Taking a favorite folder off clears the mark on a favorite inside it, not one pinned on its own")
    func removingAFavoriteClearsTheFavoritesInsideIt() async {
        let docs = makeFavorite(id: "A", path: TestFolder.docs)
        let reports = makeFavorite(id: "B", path: TestPath.docsReports)
        let pinnedReports = makeFavorite(id: "C", path: "\(TestPath.docsReports)/\(TestFolder.reports)")
        let store = store {
            $0.favorites = [docs, reports, pinnedReports]
            $0.offlineFavoriteIDs = ["A", "B", "C"]
            $0.offlinePinnedFavoriteIDs = ["A", "C"]
            $0.offlineRemoval = OfflineRemovalRequest(paths: [TestFolder.docs], names: [docs.displayName])
        }

        await store.send(.offlineRemovalConfirmed) {
            $0.offlineRemoval = nil
            $0.offlineFavoriteIDs = ["C"]
            $0.offlinePinnedFavoriteIDs = ["C"]
        }
        await store.receive(.delegate(.tab(.offlineUnpinRequested(path: TestFolder.docs))))
    }

    @Test
    func bulkOfflinePinsTheSelectedFavoritesThatAreNotOfflineYet() async {
        let first = makeFavorite(id: "A", path: TestPath.docsReports)
        let second = makeFavorite(id: "B", path: SampleName.photos, position: 1)
        let store = store {
            $0.favorites = [first, second]
            $0.isSelecting = true
            $0.selectedFavoriteIDs = ["A", "B"]
            $0.offlineFavoriteIDs = ["A"]
            $0.offlinePinnedFavoriteIDs = ["A"]
        }

        await store.send(.bulkOfflineButtonTapped) {
            $0.isSelecting = false
            $0.selectedFavoriteIDs = []
            $0.offlineFavoriteIDs = ["A", "B"]
            $0.offlinePinnedFavoriteIDs = ["A", "B"]
        }
        await store.receive(.delegate(.tab(.offlinePinRequested([second.folderItem]))))
    }

    @Test
    func bulkOfflineAsksBeforeUnpinningWhenEverySelectedFavoriteIsPinned() async {
        let first = makeFavorite(id: "A", path: TestPath.docsReports)
        let store = store {
            $0.favorites = [first]
            $0.isSelecting = true
            $0.selectedFavoriteIDs = ["A"]
            $0.offlineFavoriteIDs = ["A"]
            $0.offlinePinnedFavoriteIDs = ["A"]
        }

        await store.send(.bulkOfflineButtonTapped) {
            $0.isSelecting = false
            $0.selectedFavoriteIDs = []
            $0.offlineRemoval = OfflineRemovalRequest(paths: [TestPath.docsReports], names: [first.displayName])
        }
    }

    @Test
    func bulkOfflineWithNothingSelectedDoesNothing() async {
        let store = store { $0.favorites = [makeFavorite(id: "A")] }

        await store.send(.bulkOfflineButtonTapped)
    }

    @Test("A favorite kept only through a pinned parent comes off on its own, under its own name")
    func aFavoriteOfflineThroughAParentComesOffItself() async {
        let favorite = makeFavorite(id: "B", path: TestPath.docsReports)
        let offline = OfflineFileStore.inMemory()
        offline.setPinnedRoots([OfflinePinnedRoot(path: TestFolder.docs, isDirectory: true)])
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.offlineFavoriteIDs = ["B"]
        let store = TestStore(initialState: state) { FavoritesFeature() } withDependencies: {
            $0.offlineFileStore = offline
        }

        await store.send(.offlineToggleButtonTapped(favorite)) {
            $0.offlineRemoval = OfflineRemovalRequest(paths: [favorite.path], names: [favorite.displayName])
        }
    }

    @Test("A favorite offline with no pinned parent found asks nothing")
    func aFavoriteOfflineWithNoPinnedParentAsksNothing() async {
        let favorite = makeFavorite(id: "B", path: TestPath.docsReports)
        let store = store { $0.offlineFavoriteIDs = ["B"] }

        await store.send(.offlineToggleButtonTapped(favorite))
    }

    @Test
    func aFavoriteAtTheRootBuildsAFolderItemWithoutAParent() {
        let favorite = makeFavorite(path: TestFolder.docs)

        #expect(favorite.folderItem.name == TestFolder.docs)
        #expect(favorite.folderItem.path.isEmpty)
        #expect(favorite.folderItem.isDirectory)
        #expect(favorite.folderItem.id == TestFolder.docs)
    }
}
