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

    @Test(
        "A file result inside a pinned folder opens marked as kept, one pinned on its own also as pinned",
        arguments: [
            (OfflinePinnedRoot(path: SampleName.media, isDirectory: true), Set<String>()),
            (
                OfflinePinnedRoot(path: "\(SampleName.media)/\(SampleName.clipMP4)", isDirectory: false),
                Set(["\(SampleName.media)/\(SampleName.clipMP4)"])
            )
        ]
    )
    func searchResultTappedOnAPinnedHitMarksIt(root: OfflinePinnedRoot, pinnedIDs: Set<String>) async {
        let store = store(pinning: [root])

        await store.send(.searchResultButtonTapped(hit))
        await store.receive(\.preview.outsideListingMarked) {
            $0.preview.previewTraits.set(.outsideListing, to: true)
        }
        await store.receive(\.offline.kept) {
            $0.offline.offlinePinnedItemIDs = pinnedIDs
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
}
