import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

/// The per item Available Offline toggle: pin, unpin, and what a folder's pin covers below it.
@Suite(.isolatedDependencies)
@MainActor
struct BrowseOfflineToggleTests: OfflineDownloadsTestSupport {
    private enum Constants {
        static let other = TestFolder.capitalOther
        static let nested = "Nested"
    }

    private let photo = BrowseFixtures.file(SampleName.vacationJPG, in: TestFolder.docs)
    private let trips = BrowseFixtures.folder(TestFolder.trips, in: TestFolder.docs)
    private let other = BrowseFixtures.folder(Constants.other, in: TestFolder.docs)
    private let tripsPhoto = BrowseFixtures.file(SampleName.vacationJPG, in: TestPath.docsTrips)
    private let nested = BrowseFixtures.folder(Constants.nested, in: TestPath.docsTrips)

    @Test
    func togglingAnItemThatIsNotOfflinePinsIt() async {
        let store = BrowseFixtures.store(BrowseFixtures.loadedState(TestFolder.docs, items: [photo]))

        await store.send(.offlineToggleButtonTapped(photo))
        await store.receive(\.offline.kept) {
            $0.offline.offlineItemIDs = [photo.id]
            $0.offline.offlinePinnedItemIDs = [photo.id]
        }
        await store.receive(.delegate(.offlinePinRequested([photo])))
    }

    @Test
    func togglingAnItemYouPinnedAsksBeforeUnpinning() async {
        var state = BrowseFixtures.loadedState(TestFolder.docs, items: [trips])
        state.offline.offlineItemIDs = [trips.id]
        state.offline.offlinePinnedItemIDs = [trips.id]
        let store = BrowseFixtures.store(state)

        await store.send(.offlineToggleButtonTapped(trips))
        await store.receive(\.offline.removalRequested) {
            $0.offline.offlineRemoval = OfflineRemovalRequest(paths: [trips.id], names: [TestFolder.trips])
        }
    }

    @Test
    func confirmingTheRemovalUnpinsAndCancellingKeepsIt() async {
        var state = BrowseFixtures.loadedState(TestFolder.docs, items: [trips])
        state.offline.offlineItemIDs = [trips.id]
        state.offline.offlinePinnedItemIDs = [trips.id]
        state.offline.offlineRemoval = OfflineRemovalRequest(paths: [trips.id], names: [TestFolder.trips])
        let store = BrowseFixtures.store(state)

        await store.send(.offline(.offlineRemovalCancelled)) { $0.offline.offlineRemoval = nil }
        await store.send(.offlineToggleButtonTapped(trips))
        await store.receive(\.offline.removalRequested) {
            $0.offline.offlineRemoval = OfflineRemovalRequest(paths: [trips.id], names: [TestFolder.trips])
        }
        await store.send(.offline(.offlineRemovalConfirmed)) {
            $0.offline.offlineRemoval = nil
            $0.offline.offlineItemIDs = []
            $0.offline.offlinePinnedItemIDs = []
        }
        await store.receive(\.offline.delegate.takenOff)
        await store.receive(.delegate(.offlineUnpinRequested(path: trips.id)))
    }

    @Test
    func confirmingWithNothingPendingDoesNothing() async {
        let store = BrowseFixtures.store(BrowseFixtures.loadedState(TestFolder.docs, items: [trips]))

        await store.send(.offline(.offlineRemovalConfirmed))
    }

    @Test("A file kept through its folder comes off on its own, the folder staying pinned")
    func togglingAnItemOfflineOnlyThroughItsFolderTakesItOffAlone() async {
        var state = BrowseFixtures.loadedState(TestPath.docsTrips, items: [tripsPhoto, nested])
        state.offline.offlineItemIDs = [tripsPhoto.id, nested.id]
        let store = BrowseFixtures.store(state) {
            $0.offlineFileStore = pinnedStore([TestFolder.docs, TestPath.docsTrips])
        }
        let request = OfflineRemovalRequest(paths: [tripsPhoto.id], names: [tripsPhoto.name])

        await store.send(.offlineToggleButtonTapped(tripsPhoto))
        await store.receive(\.offline.removalRequested) { $0.offline.offlineRemoval = request }
        await store.send(.offline(.offlineRemovalConfirmed)) {
            $0.offline.offlineRemoval = nil
            $0.offline.offlineItemIDs = [nested.id]
        }
        await store.receive(\.offline.delegate.takenOff)
        await store.receive(.delegate(.offlineUnpinRequested(path: tripsPhoto.id)))
    }

    @Test("On a screen listing the device, what comes off leaves the list")
    func anOfflineScreenDropsWhatCameOff() async {
        var state = BrowseFixtures.loadedState(TestPath.docsTrips, items: [tripsPhoto, nested])
        state.isKeptOffline = true
        state.offline.offlineItemIDs = [tripsPhoto.id, nested.id]
        state.offline.offlineRemoval = OfflineRemovalRequest(paths: [tripsPhoto.id], names: [tripsPhoto.name])
        let store = BrowseFixtures.store(state)

        await store.send(.offline(.offlineRemovalConfirmed)) {
            $0.offline.offlineRemoval = nil
            $0.offline.offlineItemIDs = [nested.id]
        }
        await store.receive(\.offline.delegate.takenOff) {
            $0.items = [nested]
        }
        await store.receive(.delegate(.offlineUnpinRequested(path: tripsPhoto.id)))
    }

    @Test("Taking a folder off keeps the mark on a file inside it that is pinned on its own")
    func removingAFolderKeepsAFilePinnedOnItsOwn() async {
        var state = BrowseFixtures.loadedState(TestPath.docsTrips, items: [tripsPhoto, nested])
        state.offline.offlineItemIDs = [tripsPhoto.id, nested.id]
        state.offline.offlinePinnedItemIDs = [tripsPhoto.id]
        state.offline.offlineRemoval = OfflineRemovalRequest(paths: [TestPath.docsTrips], names: [TestFolder.trips])
        let store = BrowseFixtures.store(state)

        await store.send(.offline(.offlineRemovalConfirmed)) {
            $0.offline.offlineRemoval = nil
            $0.offline.offlineItemIDs = [tripsPhoto.id]
        }
        await store.receive(\.offline.delegate.takenOff)
        await store.receive(.delegate(.offlineUnpinRequested(path: TestPath.docsTrips)))
    }

    @Test("A file offline with no pinned folder found asks nothing")
    func togglingACoveredItemWithNoPinnedFolderDoesNothing() async {
        var state = BrowseFixtures.loadedState(TestPath.docsTrips, items: [tripsPhoto])
        state.offline.offlineItemIDs = [tripsPhoto.id]
        let store = BrowseFixtures.store(state)

        await store.send(.offlineToggleButtonTapped(tripsPhoto))
        await store.receive(\.offline.removalRequested)
    }

    @Test
    func aPinnedFolderMakesEverythingBelowItAvailableButNotAPinnedRoot() async {
        let offline = pinnedStore([TestPath.docsTrips])
        let store = BrowseFixtures.store(
            BrowseFixtures.loadedState(TestPath.docsTrips, items: [tripsPhoto, nested])
        ) {
            $0.offlineFileStore = offline
        }

        await store.send(.offlineAvailabilityRequested)
        await store.receive(\.offline.availabilityRequested)
        await store.receive(\.offline.offlineAvailabilityComputed) {
            $0.offline.offlineItemIDs = [tripsPhoto.id, nested.id]
            $0.offline.offlinePinnedItemIDs = []
        }
    }

    @Test
    func theFolderYouPinnedIsAvailableAndPinnedWhileItsSiblingIsNot() async {
        let offline = pinnedStore([TestPath.docsTrips])
        let store = BrowseFixtures.store(
            BrowseFixtures.loadedState(TestFolder.docs, items: [trips, other, photo])
        ) {
            $0.offlineFileStore = offline
        }

        await store.send(.offlineAvailabilityRequested)
        await store.receive(\.offline.availabilityRequested)
        await store.receive(\.offline.offlineAvailabilityComputed) {
            $0.offline.offlineItemIDs = [trips.id]
            $0.offline.offlinePinnedItemIDs = [trips.id]
        }
    }

    @Test
    func aFolderNamedLikeAPinnedFoldersPrefixIsNotCovered() async {
        let lookalike = BrowseFixtures.folder("Trips2", in: TestFolder.docs)
        let offline = pinnedStore([TestPath.docsTrips])
        let store = BrowseFixtures.store(BrowseFixtures.loadedState(TestFolder.docs, items: [lookalike])) {
            $0.offlineFileStore = offline
        }

        await store.send(.offlineAvailabilityRequested)
        await store.receive(\.offline.availabilityRequested)
        await store.receive(\.offline.offlineAvailabilityComputed)
        #expect(store.state.offline.offlineItemIDs.isEmpty)
        #expect(store.state.offline.offlinePinnedItemIDs.isEmpty)
    }

    @Test
    func unpinningDropsTheRootFromTheManifest() async {
        let offline = pinnedStore([TestPath.docsTrips, TestFolder.docs])
        let store = makeStore(
            freshState(),
            hold: BrowseHold(),
            offline: offline,
            browse: { _ in BrowseResult(items: [], access: BrowseTestSupport.fullAccess, path: "") }
        )

        await store.send(.unpinButtonTapped(path: TestPath.docsTrips))
        await store.receive(\.unpinFinished)
        await store.receive(\.delegate.runChanged)
        #expect(offline.pinnedRoots().map(\.path) == [TestFolder.docs])
    }

    @Test
    func unpinningAPathThatIsNotPinnedChangesNothing() async {
        let offline = pinnedStore([TestFolder.docs])
        let store = makeStore(
            freshState(),
            hold: BrowseHold(),
            offline: offline,
            browse: { _ in BrowseResult(items: [], access: BrowseTestSupport.fullAccess, path: "") }
        )

        await store.send(.unpinButtonTapped(path: TestPath.docsTrips))
        await store.receive(\.unpinFinished)
        await store.receive(\.delegate.runChanged)
        #expect(offline.pinnedRoots().map(\.path) == [TestFolder.docs])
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

    @Test
    func bulkOfflinePinsEverySelectedItemThatIsNotOfflineYet() async {
        var state = BrowseFixtures.loadedState(TestFolder.docs, items: [photo, trips, other])
        state.isSelecting = true
        state.selectedItemIDs = [photo.id, trips.id]
        state.offline.offlineItemIDs = [trips.id]
        state.offline.offlinePinnedItemIDs = [trips.id]
        let store = BrowseFixtures.store(state)

        await store.send(.bulkOfflineButtonTapped) {
            $0.isSelecting = false
            $0.selectedItemIDs = []
        }
        await store.receive(\.offline.kept) {
            $0.offline.offlineItemIDs = [photo.id, trips.id]
            $0.offline.offlinePinnedItemIDs = [photo.id, trips.id]
        }
        await store.receive(.delegate(.offlinePinRequested([photo])))
    }

    @Test
    func bulkOfflineAsksBeforeUnpinningWhenEverySelectedItemIsAlreadyOffline() async {
        var state = BrowseFixtures.loadedState(TestFolder.docs, items: [trips, other])
        state.isSelecting = true
        state.selectedItemIDs = [trips.id, other.id]
        state.offline.offlineItemIDs = [trips.id, other.id]
        state.offline.offlinePinnedItemIDs = [trips.id]
        let store = BrowseFixtures.store(state)

        await store.send(.bulkOfflineButtonTapped) {
            $0.isSelecting = false
            $0.selectedItemIDs = []
        }
        await store.receive(\.offline.removalRequested) {
            $0.offline.offlineRemoval = OfflineRemovalRequest(paths: [trips.id], names: [TestFolder.trips])
        }
        await store.send(.offline(.offlineRemovalConfirmed)) {
            $0.offline.offlineRemoval = nil
            $0.offline.offlineItemIDs = [other.id]
            $0.offline.offlinePinnedItemIDs = []
        }
        await store.receive(\.offline.delegate.takenOff)
        await store.receive(.delegate(.offlineUnpinRequested(path: trips.id)))
    }

    @Test("Items kept only through a pinned folder come off on their own, each named")
    func bulkOfflineOnItemsOfflineOnlyThroughAFolderTakesThemOff() async {
        var state = BrowseFixtures.loadedState(TestPath.docsTrips, items: [tripsPhoto, nested])
        state.isSelecting = true
        state.selectedItemIDs = [tripsPhoto.id, nested.id]
        state.offline.offlineItemIDs = [tripsPhoto.id, nested.id]
        let store = BrowseFixtures.store(state) { $0.offlineFileStore = pinnedStore([TestPath.docsTrips]) }

        await store.send(.bulkOfflineButtonTapped) {
            $0.isSelecting = false
            $0.selectedItemIDs = []
        }
        await store.receive(\.offline.removalRequested) {
            $0.offline.offlineRemoval = OfflineRemovalRequest(
                paths: [nested.id, tripsPhoto.id],
                names: [nested.name, tripsPhoto.name]
            )
        }
    }

    @Test("Items offline with no pinned folder found ask nothing")
    func bulkOfflineOnItemsWithNoPinnedFolderAsksNothing() async {
        var state = BrowseFixtures.loadedState(TestPath.docsTrips, items: [tripsPhoto])
        state.isSelecting = true
        state.selectedItemIDs = [tripsPhoto.id]
        state.offline.offlineItemIDs = [tripsPhoto.id]
        let store = BrowseFixtures.store(state)

        await store.send(.bulkOfflineButtonTapped) {
            $0.isSelecting = false
            $0.selectedItemIDs = []
        }
        await store.receive(\.offline.removalRequested)
    }

    @Test
    func bulkOfflineWithNothingSelectedDoesNothing() async {
        let store = BrowseFixtures.store(BrowseFixtures.loadedState(TestFolder.docs, items: [photo]))

        await store.send(.bulkOfflineButtonTapped)
    }
}
