import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSettings
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseOfflineFeatureTests {
    private let trips = BrowseFixtures.folder(TestFolder.trips, in: TestFolder.docs)
    private let tripsPhoto = BrowseFixtures.file(SampleName.vacationJPG, in: TestPath.docsTrips)
    private let tripsFolder = BrowseFixtures.folder(TestFolder.capitalOther, in: TestPath.docsTrips)
    private let hit = BrowseFixtures.file(SampleName.vacationJPG, in: TestFolder.docs)

    private func state(previewHitID: FileItem.ID? = nil) -> BrowseOfflineFeature.State {
        var state = BrowseOfflineFeature.State(cacheScope: TestID.name(), directoryPath: TestFolder.docs)
        state.previewHitID = previewHitID
        return state
    }

    @Test("A search hit open in the preview keeps its marks when the listing is worked out again")
    func availabilityKeepsAPreviewHitOutsideTheListing() async {
        var initial = state(previewHitID: hit.id)
        initial.offlineItemIDs = [hit.id]
        initial.offlinePinnedItemIDs = [hit.id]
        let store = TestStore(initialState: initial) { BrowseOfflineFeature() }

        await store.send(.offlineAvailabilityComputed(all: [trips.id], pinned: [])) {
            $0.offlineItemIDs = [trips.id, hit.id]
        }
    }

    @Test("A listing with no items clears every mark without reading the device")
    func availabilityOfAnEmptyListingClearsTheMarks() async {
        var initial = state()
        initial.offlineItemIDs = [trips.id]
        initial.offlinePinnedItemIDs = [trips.id]
        let store = TestStore(initialState: initial) { BrowseOfflineFeature() }

        await store.send(.availabilityRequested([])) {
            $0.offlineItemIDs = []
            $0.offlinePinnedItemIDs = []
        }
    }

    @Test("A listing is classified against the pinned roots and the stored copies on the device")
    func availabilityReadsTheDevice() async {
        let offline = OfflineFileStore.inMemory(localURLs: [hit.id: URL(fileURLWithPath: TestPath.docsLowercase)])
        offline.setPinnedRoots([OfflinePinnedRoot(path: trips.id, isDirectory: true)])
        let store = TestStore(initialState: state()) { BrowseOfflineFeature() } withDependencies: {
            $0.offlineFileStore = offline
        }

        await store.send(.availabilityRequested([trips, tripsPhoto, hit]))
        await store.receive(.offlineAvailabilityComputed(all: [trips.id, tripsPhoto.id, hit.id], pinned: [trips.id])) {
            $0.offlineItemIDs = [trips.id, tripsPhoto.id, hit.id]
            $0.offlinePinnedItemIDs = [trips.id]
        }
    }

    @Test("A search hit that opens after the listing was handed over keeps its marks in the answer")
    func aHitOpenedBeforeTheAnswerKeepsItsMarks() async {
        let store = TestStore(initialState: state()) { BrowseOfflineFeature() }

        await store.send(.kept([hit.id], isPinned: false)) { $0.offlineItemIDs = [hit.id] }
        await store.send(.previewHitChanged(hit.id)) { $0.previewHitID = hit.id }
        await store.send(.offlineAvailabilityComputed(all: [trips.id], pinned: [trips.id])) {
            $0.offlineItemIDs = [trips.id, hit.id]
            $0.offlinePinnedItemIDs = [trips.id]
        }
    }

    @Test("A hit that closes before the answer arrives loses its marks with the listing")
    func aHitClosedMidRequestDropsItsMarks() async {
        var initial = state(previewHitID: hit.id)
        initial.offlineItemIDs = [hit.id]
        let store = TestStore(initialState: initial) { BrowseOfflineFeature() }

        await store.send(.previewHitChanged(nil)) { $0.previewHitID = nil }
        await store.send(.offlineAvailabilityComputed(all: [trips.id], pinned: [])) {
            $0.offlineItemIDs = [trips.id]
        }
    }

    @Test("Keeping marks the items, and pinning also marks them pinned")
    func keepingMarksTheItems() async {
        let store = TestStore(initialState: state()) { BrowseOfflineFeature() }

        await store.send(.kept([tripsPhoto.id], isPinned: false)) { $0.offlineItemIDs = [tripsPhoto.id] }
        await store.send(.kept([trips.id], isPinned: true)) {
            $0.offlineItemIDs = [tripsPhoto.id, trips.id]
            $0.offlinePinnedItemIDs = [trips.id]
        }
    }

    @Test("Items a screen above took off the device lose their marks, with everything under them")
    func keptItemsRemovedDropTheirMarks() async {
        var initial = state()
        initial.offlineItemIDs = [trips.id, tripsPhoto.id, hit.id]
        initial.offlinePinnedItemIDs = [trips.id, hit.id]
        let store = TestStore(initialState: initial) { BrowseOfflineFeature() }

        await store.send(.keptItemsRemoved(paths: [trips.id])) {
            $0.offlineItemIDs = [hit.id]
            $0.offlinePinnedItemIDs = [hit.id]
        }
    }

    @Test("A removal request opens the confirmation, and a request with nothing to remove closes it")
    func removalRequestedOpensTheConfirmation() async {
        let request = OfflineRemovalRequest(paths: [trips.id], names: [TestFolder.trips])
        let store = TestStore(initialState: state()) { BrowseOfflineFeature() }

        await store.send(.removalRequested(request)) { $0.offlineRemoval = request }
        await store.send(.removalRequested(nil)) { $0.offlineRemoval = nil }
    }

    @Test("Taking a folder off keeps a file pinned on its own and tells the screen what came off")
    func confirmingTellsTheScreenWhatCameOff() async {
        var initial = state()
        initial.offlineItemIDs = [trips.id, tripsPhoto.id, tripsFolder.id]
        initial.offlinePinnedItemIDs = [trips.id, tripsPhoto.id]
        initial.offlineRemoval = OfflineRemovalRequest(paths: [trips.id], names: [TestFolder.trips])
        let store = TestStore(initialState: initial) { BrowseOfflineFeature() }

        await store.send(.offlineRemovalConfirmed) {
            $0.offlineRemoval = nil
            $0.offlineItemIDs = [tripsPhoto.id]
            $0.offlinePinnedItemIDs = [tripsPhoto.id]
        }
        await store.receive(.delegate(.takenOff(paths: [trips.id])))
    }

    @Test("Taking off the last item of a kept folder tells the screen its folder emptied")
    func confirmingAnEmptiedFolderSaysSo() async {
        var initial = state()
        initial.offlineItemIDs = [hit.id]
        initial.offlineRemoval = OfflineRemovalRequest(
            paths: [TestFolder.docs],
            names: [hit.name],
            emptiedFolderName: TestFolder.docs
        )
        let store = TestStore(initialState: initial) { BrowseOfflineFeature() }

        await store.send(.offlineRemovalConfirmed) {
            $0.offlineRemoval = nil
            $0.offlineItemIDs = []
        }
        await store.receive(.delegate(.keptFolderEmptied(paths: [TestFolder.docs])))
    }

    @Test("Cancelling drops the request, and confirming with none pending does nothing")
    func cancellingDropsTheRequest() async {
        var initial = state()
        initial.offlineRemoval = OfflineRemovalRequest(paths: [trips.id], names: [TestFolder.trips])
        let store = TestStore(initialState: initial) { BrowseOfflineFeature() }

        await store.send(.offlineRemovalCancelled) { $0.offlineRemoval = nil }
        await store.send(.offlineRemovalConfirmed)
    }

    @Test("A screen built for a pinned file starts with that file marked pinned")
    func pinnedStartMarksTheFile() {
        let state = BrowseOfflineFeature.State(
            cacheScope: TestID.name(),
            directoryPath: TestFolder.docs,
            pinned: [hit.id]
        )

        #expect(state.offlineItemIDs == [hit.id])
        #expect(state.offlinePinnedItemIDs == [hit.id])
    }
}
