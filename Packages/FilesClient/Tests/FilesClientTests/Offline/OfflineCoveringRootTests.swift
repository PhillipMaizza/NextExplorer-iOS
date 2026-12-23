import CoreModels
@testable import FilesClient
import Testing
import TestUtils

struct OfflineCoveringRootTests {
    private enum Constants {
        static let tripsPhoto = TestPath.docsTripsPhoto
        static let siblingPhoto = "Docs/Trips2/a.jpg"
    }

    private func store(_ roots: [OfflinePinnedRoot]) -> OfflineFileStore {
        let store = OfflineFileStore.inMemory()
        store.setPinnedRoots(roots)
        return store
    }

    @Test("The nearest of two pinned folders around a path keeps it")
    func theNearestFolderWins() {
        let store = store([
            OfflinePinnedRoot(path: TestFolder.docs, isDirectory: true),
            OfflinePinnedRoot(path: TestPath.docsTrips, isDirectory: true),
        ])

        #expect(store.coveringRoot(of: Constants.tripsPhoto) == TestPath.docsTrips)
    }

    @Test("A pinned file keeps nothing below it")
    func aPinnedFileCoversNothing() {
        let store = store([OfflinePinnedRoot(path: TestPath.docsTrips, isDirectory: false)])

        #expect(store.coveringRoot(of: Constants.tripsPhoto) == nil)
    }

    @Test(
        "A sibling that shares a name prefix, the folder itself and its parent are not covered",
        arguments: [Constants.siblingPhoto, TestPath.docsTrips, TestFolder.docs, TestPath.root]
    )
    func pathsAPinDoesNotCover(path: String) {
        let store = store([OfflinePinnedRoot(path: TestPath.docsTrips, isDirectory: true)])

        #expect(store.coveringRoot(of: path) == nil)
    }
}
