import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import FilesSupport
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

/// The pure `displayedItems` and `displayedSearchResults` properties, checked against hand built
/// state rather than through the reducer: sorting and filtering are derived, so no action produces them.
@Suite(.isolatedDependencies)
@MainActor
struct BrowseSortAndVisibilityTests {
    private func makeState(
        shouldShowHiddenFiles: Bool = true,
        sortOption: SortOption = .name,
        sortDirection: SortDirection = .ascending,
        items: [FileItem] = []
    ) -> BrowseFeature.State {
        var state = BrowseFixtures.state(items: items)
        state.$preferences.withLock { $0 = UserPreferences(
            shouldShowHiddenFiles: shouldShowHiddenFiles,
            shouldShowThumbnails: true
        ) }
        state.rootSort = FolderSort(field: sortOption.rawValue, isAscending: sortDirection == .ascending)
        return state
    }

    // MARK: Sorting

    struct SortCase: Sendable, CustomTestStringConvertible {
        let option: SortOption
        let direction: SortDirection
        /// Listed in the opposite order of `expected`, so the sort has to move them.
        let items: [FileItem]
        let expected: [String]

        var testDescription: String {
            "\(option) \(direction)"
        }
    }

    private nonisolated static let older = BrowseFixtures.file("older.txt", modified: MockDate.date)
    private nonisolated static let newer = BrowseFixtures.file(
        "newer.txt",
        modified: MockDate.date.addingTimeInterval(1_000)
    )
    private nonisolated static let small = BrowseFixtures.file("small.txt", size: 10)
    private nonisolated static let large = BrowseFixtures.file("large.txt", size: 1_000)
    private nonisolated static let photo = BrowseFixtures.file(TestFile.photo)
    private nonisolated static let notes = BrowseFixtures.file(SampleName.notesText)
    private nonisolated static let fileA = BrowseFixtures.file(TestFile.aText)
    private nonisolated static let fileB = BrowseFixtures.file(TestFile.bText)

    @Test(
        "Files sort within their group by the chosen option and direction",
        arguments: [
            SortCase(
                option: .name,
                direction: .ascending,
                items: [fileB, fileA],
                expected: [TestFile.aText, TestFile.bText]
            ),
            SortCase(
                option: .name,
                direction: .descending,
                items: [fileA, fileB],
                expected: [TestFile.bText, TestFile.aText]
            ),
            SortCase(option: .size, direction: .ascending, items: [large, small], expected: ["small.txt", "large.txt"]),
            SortCase(
                option: .size,
                direction: .descending,
                items: [small, large],
                expected: ["large.txt", "small.txt"]
            ),
            SortCase(
                option: .dateModified,
                direction: .ascending,
                items: [newer, older],
                expected: ["older.txt", "newer.txt"]
            ),
            SortCase(
                option: .dateModified,
                direction: .descending,
                items: [older, newer],
                expected: ["newer.txt", "older.txt"]
            ),
            SortCase(
                option: .kind,
                direction: .ascending,
                items: [notes, photo],
                expected: [TestFile.photo, SampleName.notesText]
            ),
            SortCase(
                option: .kind,
                direction: .descending,
                items: [photo, notes],
                expected: [SampleName.notesText, TestFile.photo]
            ),
        ]
    )
    func filesSortWithinTheirGroup(_ sort: SortCase) {
        let state = makeState(sortOption: sort.option, sortDirection: sort.direction, items: sort.items)

        #expect(state.displayedItems.map(\.name) == sort.expected)
    }

    @Test(
        "Folders sort before files whatever the option and direction",
        arguments: [SortOption.name, .size, .dateModified, .kind],
        [SortDirection.ascending, .descending]
    )
    func foldersAlwaysSortBeforeFiles(option: SortOption, direction: SortDirection) {
        let state = makeState(
            sortOption: option,
            sortDirection: direction,
            items: [BrowseFixtures.file("aaa.txt"), BrowseFixtures.folder("zzz")]
        )

        #expect(state.displayedItems.map(\.name) == ["zzz", "aaa.txt"])
    }

    @Test(
        "Items that tie keep the order they arrived in",
        arguments: SortOption.allCases,
        SortDirection.allCases
    )
    func tiesKeepTheirOrder(option: SortOption, direction: SortDirection) {
        let tied = [TestFolder.docs, "", TestFolder.trips].map { BrowseFixtures.file(TestFile.aText, in: $0) }

        #expect(FileItem.sorted(tied, by: option, direction: direction) == tied)
    }

    @Test("A narrowed listing keeps reading, sharing and downloading and drops every write")
    func narrowedAccessKeepsOnlyTheReadRights() {
        #expect(
            BrowseFeature.shownAccess(BrowseTestSupport.fullAccess, isNarrowed: true) == FileAccess(
                canRead: true,
                canWrite: false,
                canUpload: false,
                canDelete: false,
                canShare: true,
                canDownload: true,
                canCreateFolder: false,
                canCreateFile: false
            )
        )
        #expect(BrowseFeature.shownAccess(BrowseTestSupport.fullAccess, isNarrowed: false) == BrowseTestSupport
            .fullAccess)
    }

    // MARK: Hidden files

    struct HiddenCase: Sendable, CustomTestStringConvertible {
        let shouldShowHiddenFiles: Bool
        let expected: Set<String>

        var testDescription: String {
            "showHiddenFiles \(shouldShowHiddenFiles)"
        }
    }

    private nonisolated static let hiddenCases = [
        HiddenCase(shouldShowHiddenFiles: false, expected: ["visible.txt"]),
        HiddenCase(shouldShowHiddenFiles: true, expected: ["visible.txt", TestFile.hiddenFile]),
    ]

    @Test("Hidden files show only when the preference is on", arguments: hiddenCases)
    func hiddenFilesFollowThePreference(_ hidden: HiddenCase) {
        let state = makeState(
            shouldShowHiddenFiles: hidden.shouldShowHiddenFiles,
            items: [BrowseFixtures.file("visible.txt"), BrowseFixtures.file(TestFile.hiddenFile, kind: TestKind.text)]
        )

        #expect(Set(state.displayedItems.map(\.name)) == hidden.expected)
        #expect(state.displayedItems.count == hidden.expected.count)
    }

    @Test("Hidden search results show only when the preference is on", arguments: hiddenCases)
    func displayedSearchResultsFollowThePreference(_ hidden: HiddenCase) {
        var state = makeState(shouldShowHiddenFiles: hidden.shouldShowHiddenFiles)
        state.search.searchResults = [
            SearchResultItem(name: "visible.txt", path: "", kind: TestKind.text),
            SearchResultItem(name: TestFile.hiddenFile, path: "", kind: TestKind.text),
        ]

        #expect(Set(state.displayedSearchResults?.map(\.name) ?? []) == hidden.expected)
        #expect(state.displayedSearchResults?.count == hidden.expected.count)
    }

    @Test("A search that returned no matches shows an empty list, not no search")
    func displayedSearchResultsIsEmptyWhenSearchReturnedNoMatches() {
        var state = makeState()
        state.search.searchResults = []

        #expect(state.displayedSearchResults?.isEmpty == true)
    }

    @Test("Search hits can be selected together, and those outside the open folder offer what the server decides")
    func selectingSearchHits() async {
        let outside = SearchResultItem(name: TestFile.photo, path: TestFolder.inbox, kind: TestKind.text)
        var state = BrowseFixtures.loadedState(TestFolder.docs)
        state.search.searchQuery = "photo"
        state.isSelecting = true
        state.search.searchResults = [outside]
        let store = TestStore(initialState: state) { BrowseFeature() }

        await store.send(.selectAllButtonTapped) { $0.selectedItemIDs = [outside.id] }
        #expect(store.state.isAllSelected)
        #expect(store.state.selectedItems.map(\.id) == [outside.id])
        let actions = store.state.actions(for: store.state.selectedItems)
        #expect(actions.canMove && actions.canCopy && actions.canDelete)
        #expect(!actions.canRename)
    }
}
