import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
@testable import FilesPreview
import FilesSupportTestSupport
import Foundation
import NXTFoundation
import Testing
import TestUtils

/// A search hit opens outside the listing the offline marks come from, so it is marked kept or
/// pinned when it opens, and its preview offers the removal instead of keeping it again.
@Suite(.isolatedDependencies)
@MainActor
struct BrowseSearchHitOfflineTests {
    private let opened = FileItem(
        name: SampleName.clipMP4,
        path: SampleName.media,
        dateModified: MockDate.date,
        size: 0,
        kind: TestKind.video
    )
    private let hit = SearchResultItem(
        name: SampleName.clipMP4,
        path: SampleName.media,
        kind: SearchResultItem.fileKind
    )

    private func store(pinning roots: [OfflinePinnedRoot]) -> TestStoreOf<BrowseFeature> {
        let offline = OfflineFileStore.inMemory()
        offline.setPinnedRoots(roots)
        return BrowseFixtures.store { $0.offlineFileStore = offline }
    }

    @Test("A file result inside a pinned folder opens marked as kept, so its preview offers the removal")
    func searchResultTappedInsideAPinnedFolderMarksItKept() async {
        let store = store(pinning: [OfflinePinnedRoot(path: SampleName.media, isDirectory: true)])

        await store.send(.searchResultButtonTapped(hit))
        await store.receive(\.preview.outsideListingMarked) {
            $0.preview.previewTraits.set(.outsideListing, to: true)
        }
        await store.receive(\.offline.kept) {
            $0.offline.offlineItemIDs = [opened.id]
        }
        await store.receive(.rowButtonTapped(opened))
        await store.receive(\.preview.opened) {
            $0.preview.previewItem = opened
        }
        await store.receive(\.offline.previewHitChanged) {
            $0.offline.previewHitID = opened.id
        }
    }

    @Test("A file result pinned on its own opens marked as pinned")
    func searchResultTappedOnAPinnedFileMarksItPinned() async {
        let store = store(pinning: [OfflinePinnedRoot(path: opened.id, isDirectory: false)])

        await store.send(.searchResultButtonTapped(hit))
        await store.receive(\.preview.outsideListingMarked) {
            $0.preview.previewTraits.set(.outsideListing, to: true)
        }
        await store.receive(\.offline.kept) {
            $0.offline.offlinePinnedItemIDs = [opened.id]
            $0.offline.offlineItemIDs = [opened.id]
        }
        await store.receive(.rowButtonTapped(opened))
        await store.receive(\.preview.opened) {
            $0.preview.previewItem = opened
        }
        await store.receive(\.offline.previewHitChanged) {
            $0.offline.previewHitID = opened.id
        }
    }

    @Test("A file result a pinned folder only shares a name prefix with stays unmarked")
    func searchResultTappedBesideAPinnedFolderStaysUnmarked() async {
        let store = store(pinning: [OfflinePinnedRoot(path: String(SampleName.media.dropLast()), isDirectory: true)])

        await store.send(.searchResultButtonTapped(hit))
        await store.receive(\.preview.outsideListingMarked) {
            $0.preview.previewTraits.set(.outsideListing, to: true)
        }
        await store.receive(.rowButtonTapped(opened))
        await store.receive(\.preview.opened) {
            $0.preview.previewItem = opened
        }
        await store.receive(\.offline.previewHitChanged) {
            $0.offline.previewHitID = opened.id
        }
    }

    @Test("Working the listing's marks out again keeps the open hit's own marks")
    func aRecomputeKeepsTheOpenHitsMarks() async {
        var state = BrowseFixtures.loadedState(TestFolder.docs)
        state.preview.previewTraits.set(.outsideListing, to: true)
        state.preview.previewItem = opened
        state.offline.previewHitID = opened.id
        state.offline.offlineItemIDs = [opened.id]
        state.offline.offlinePinnedItemIDs = [opened.id]
        let store = BrowseFixtures.store(state)

        await store.send(.offline(.offlineAvailabilityComputed(all: [], pinned: [])))
    }

    @Test("Once the hit's preview is closed, a recompute drops its marks")
    func aRecomputeAfterThePreviewDropsTheHitsMarks() async {
        var state = BrowseFixtures.loadedState(TestFolder.docs)
        state.offline.offlineItemIDs = [opened.id]
        let store = BrowseFixtures.store(state)

        await store.send(.offline(.offlineAvailabilityComputed(all: [], pinned: []))) {
            $0.offline.offlineItemIDs = []
        }
    }
}
