import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesSettings
import FilesSettingsTestSupport
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct OfflineUnpinManifestTests: OfflineDownloadsTestSupport {
    private let tripsPhoto = BrowseFixtures.file(SampleName.vacationJPG, in: TestPath.docsTrips)

    @Test("Unpinning drops only that root from the manifest", arguments: [
        ([TestPath.docsTrips, TestFolder.docs], [TestFolder.docs]),
        ([TestFolder.docs], [TestFolder.docs]),
        ([TestPath.docsTrips], []),
        ([], []),
    ])
    func unpinningDropsOnlyThatRoot(pinned: [String], remaining: [String]) async {
        let offline = pinnedStore(pinned)
        let store = makeStore(
            freshState(),
            hold: BrowseHold(),
            offline: offline,
            browse: { _ in BrowseResult(items: [], access: BrowseTestSupport.fullAccess, path: "") }
        )

        await store.send(.unpinButtonTapped(path: TestPath.docsTrips))
        await store.receive(\.unpinFinished)
        await store.receive(\.delegate.runChanged)
        #expect(offline.pinnedRoots().map(\.path) == remaining)
    }

    @Test("Taking off a file inside a pinned folder leaves it out of the folder, which stays pinned")
    func unpinningAPathInsideAPinnedFolderExcludesIt() async {
        let offline = pinnedStore([TestPath.docsTrips])
        let store = makeStore(
            freshState(),
            hold: BrowseHold(),
            offline: offline,
            browse: { _ in BrowseResult(items: [], access: BrowseTestSupport.fullAccess, path: "") }
        )

        await store.send(.unpinButtonTapped(path: tripsPhoto.id))
        await store.receive(\.unpinFinished)
        await store.receive(\.delegate.runChanged)
        #expect(offline.pinnedRoots() == [
            OfflinePinnedRoot(path: TestPath.docsTrips, isDirectory: true, excludedPaths: [tripsPhoto.id]),
        ])
    }
}
