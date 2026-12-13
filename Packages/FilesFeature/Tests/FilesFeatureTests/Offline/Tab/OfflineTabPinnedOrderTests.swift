import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupport
import Foundation
import Testing
import TestUtils

/// Which pinned items the Offline tab shows and in what order, for the list and the grid alike.
struct OfflineTabPinnedOrderTests {
    private enum Constants {
        static let banana = "Docs/banana.txt"
        static let apple = "Photos/Apple"
        static let cherry = "cherry.jpg"
        static let bananaSize: Int64 = 300
        static let appleSize: Int64 = 100
        static let cherrySize: Int64 = 200
    }

    /// Pinned in this order: banana, apple, cherry.
    private let usages: IdentifiedArrayOf<OfflinePinnedRootUsage> = [
        OfflinePinnedRootUsage(
            root: OfflinePinnedRoot(path: Constants.banana, isDirectory: false), sizeBytes: Constants.bananaSize
        ),
        OfflinePinnedRootUsage(
            root: OfflinePinnedRoot(path: Constants.apple, isDirectory: true), sizeBytes: Constants.appleSize
        ),
        OfflinePinnedRootUsage(
            root: OfflinePinnedRoot(path: Constants.cherry, isDirectory: false), sizeBytes: Constants.cherrySize
        ),
    ]

    private func order(
        query: String = "",
        _ sort: OfflineTabFeature.SortOption,
        _ direction: BrowseFeature.SortDirection = .ascending
    ) -> [String] {
        var state = OfflineTabFeature.State()
        state.searchQuery = query
        state.sortOption = sort
        state.sortDirection = direction
        return state.displayedPinned(from: usages).map(\.root.path)
    }

    @Test(
        "name sorts by the last path component, size by space used, date added keeps the pin order; descending reverses",
        arguments: [
            (OfflineTabFeature.SortOption.name, [Constants.apple, Constants.banana, Constants.cherry]),
            (.size, [Constants.apple, Constants.cherry, Constants.banana]),
            (.dateAdded, [Constants.banana, Constants.apple, Constants.cherry]),
        ]
    )
    func sorting(sort: OfflineTabFeature.SortOption, ascending: [String]) {
        #expect(order(sort) == ascending)
        #expect(order(sort, .descending) == ascending.reversed())
    }

    @Test
    func searchKeepsOnlyMatchingNamesAndNeverMatchesTheFolderPath() {
        #expect(order(query: "app", .name) == [Constants.apple])
        #expect(order(query: SampleName.photos, .name).isEmpty, "Only the item's own name is searched")
        #expect(order(query: "zzz", .name).isEmpty)
    }

    @Test
    func theGridAsksForFoldersAndFilesSeparatelyEachInTheSameOrder() {
        var state = OfflineTabFeature.State()
        state.sortOption = .name
        state.sortDirection = .descending

        #expect(state.displayedPinned(from: usages, isDirectory: true).map(\.root.path) == [Constants.apple])
        #expect(
            state.displayedPinned(from: usages, isDirectory: false).map(\.root.path)
                == [Constants.cherry, Constants.banana]
        )
        #expect(state.displayedPinned(from: usages).count == 3)
    }
}
