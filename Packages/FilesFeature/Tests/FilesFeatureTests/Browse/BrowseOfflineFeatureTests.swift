import ComposableArchitecture
import CoreModels
@testable import FilesFeature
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

    private func state(
        items: IdentifiedArrayOf<FileItem>,
        previewHitID: FileItem.ID? = nil
    ) -> BrowseOfflineFeature.State {
        BrowseOfflineFeature.State(
            cacheScope: TestID.name(),
            directoryPath: TestFolder.docs,
            items: items,
            previewHitID: previewHitID
        )
    }

    @Test("A search hit open in the preview keeps its marks when the listing is worked out again")
    func availabilityKeepsAPreviewHitOutsideTheListing() async {
        var initial = state(items: [trips], previewHitID: hit.id)
        initial.offlineItemIDs = [hit.id]
        initial.offlinePinnedItemIDs = [hit.id]
        let store = TestStore(initialState: initial) { BrowseOfflineFeature() }

        await store.send(.offlineAvailabilityComputed(all: [trips.id], pinned: [])) {
            $0.offlineItemIDs = [trips.id, hit.id]
        }
    }

    @Test("A listing with no items clears every mark without reading the device")
    func availabilityOfAnEmptyListingClearsTheMarks() {
        var initial = state(items: [])
        initial.offlineItemIDs = [trips.id]
        initial.offlinePinnedItemIDs = [trips.id]

        _ = BrowseOfflineFeature().availability(&initial)

        #expect(initial.offlineItemIDs.isEmpty)
        #expect(initial.offlinePinnedItemIDs.isEmpty)
    }

    @Test("Taking a folder off keeps a file pinned on its own and tells the screen what came off")
    func confirmingTellsTheScreenWhatCameOff() async {
        var initial = state(items: [trips])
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
        var initial = state(items: [hit])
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
        var initial = state(items: [trips])
        initial.offlineRemoval = OfflineRemovalRequest(paths: [trips.id], names: [TestFolder.trips])
        let store = TestStore(initialState: initial) { BrowseOfflineFeature() }

        await store.send(.offlineRemovalCancelled) { $0.offlineRemoval = nil }
        await store.send(.offlineRemovalConfirmed)
    }
}
