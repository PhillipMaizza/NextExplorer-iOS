import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSettings
import FilesSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct OfflineTabTableSortAndSelectionTests {
    private let pinned = OfflinePinnedRootUsage(
        root: OfflinePinnedRoot(path: SampleName.documents, isDirectory: true), sizeBytes: 50
    )
    private let otherPinned = OfflinePinnedRootUsage(
        root: OfflinePinnedRoot(path: TestPath.photosPhoto, isDirectory: false), sizeBytes: 20
    )
    private let saved = LocalDownload(
        url: URL(fileURLWithPath: "\(TestPath.tmpDownloads)a.pdf"), fileName: "a.pdf", size: 5,
        modifiedDate: MockDate.date
    )

    @Test(arguments: [
        (OfflineTabFeature.SortOption.name, BrowseFeature.SortDirection.ascending, SortOrder.forward, true),
        (.name, .descending, .reverse, true),
        (.size, .ascending, .forward, false),
        (.size, .descending, .reverse, false),
    ])
    func theSortArrowFollowsTheStoresOptionAndDirection(
        option: OfflineTabFeature.SortOption,
        direction: BrowseFeature.SortDirection,
        order: SortOrder,
        isName: Bool
    ) throws {
        var state = OfflineTabFeature.State()
        state.sortOption = option
        state.sortDirection = direction

        let comparator = try #require(state.tableSortOrder.first)
        #expect(state.tableSortOrder.count == 1)
        #expect(comparator.order == order)
        #expect(comparator.keyPath == (isName ? \OfflineTableRow.sortName : \OfflineTableRow.sortSize) as AnyKeyPath)
    }

    @Test
    func dateAddedHasNoColumnSoNoArrow() {
        var state = OfflineTabFeature.State()
        state.sortOption = .dateAdded

        #expect(state.tableSortOrder.isEmpty)
    }

    @Test
    func aHeaderTapSortsANewColumnAscendingAndFlipsTheSortedOne() async {
        let store = TestStore(initialState: OfflineTabFeature.State()) { OfflineTabFeature() }

        await store.send(.sortHeaderButtonTapped(.name)) { $0.sortDirection = .descending }
        await store.send(.sortHeaderButtonTapped(.size)) {
            $0.sortOption = .size
            $0.sortDirection = .ascending
        }
        await store.send(.sortHeaderButtonTapped(.size)) { $0.sortDirection = .descending }
        await store.send(.sortHeaderButtonTapped(.name)) {
            $0.sortOption = .name
            $0.sortDirection = .ascending
        }
    }

    @Test
    func pickedRowsAreReportedOnlyInSelectMode() {
        var state = OfflineTabFeature.State()
        state.selectedPinnedPaths = [pinned.root.path]
        state.selectedDownloadIDs = [saved.id]
        let rows = OfflineTableRow.rows(pinned: [pinned, otherPinned], saved: [saved])

        #expect(state.selectedRowIDs(in: rows) == nil)
        state.isSelecting = true
        #expect(state.selectedRowIDs(in: rows) == [OfflineTableRow.pinned(pinned).id, OfflineTableRow.saved(saved).id])
        #expect(state.isSelected(.pinned(otherPinned)) == false)
    }

    @Test
    func pickedPinnedPathsKeepTheShownOrder() {
        var state = OfflineTabFeature.State()
        state.selectedPinnedPaths = [pinned.root.path, otherPinned.root.path, "gone"]

        #expect(
            state.selectedPinnedPaths(among: [otherPinned.root.path, "other", pinned.root.path])
                == [otherPinned.root.path, pinned.root.path]
        )
    }
}
