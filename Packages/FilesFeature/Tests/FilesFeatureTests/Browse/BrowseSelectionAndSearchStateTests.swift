import CoreModels
import DesignSystem
@testable import FilesFeature
import FilesSupportTestSupport
import Testing
import TestUtils

@MainActor
struct BrowseSelectionAndSearchStateTests {
    private let first = BrowseFixtures.file(TestFile.aText, in: SampleName.documents)
    private let second = BrowseFixtures.file(TestFile.bText, in: SampleName.documents)

    @Test("Select All reads as on only when every shown item is selected and there is something to select", arguments: [
        ([TestFile.aText, TestFile.bText], true),
        ([TestFile.aText], false),
        ([], false),
    ])
    func selectAllNeedsEveryShownItem(selected: [String], isAll: Bool) {
        var state = BrowseFixtures.loadedState(SampleName.documents, items: [first, second])
        state.selectedItemIDs = Set(selected.map { BrowseFixtures.file($0, in: SampleName.documents).id })

        #expect(state.isAllSelected == isAll)
    }

    @Test("An empty folder has nothing to select all of")
    func anEmptyFolderIsNeverAllSelected() {
        #expect(!BrowseFixtures.loadedState(SampleName.documents, items: []).isAllSelected)
    }

    @Test("The search spinner shows while a search or its volume lane is still loading", arguments: [
        ("", DataPhase.loading, DataPhase.loading, false),
        (TestFile.aText, .loading, .idle, true),
        (TestFile.aText, .idle, .loading, true),
        (TestFile.aText, .idle, .idle, false),
        (TestFile.aText, .loaded, .loaded, false),
    ])
    func aSearchLaneIsPendingWhileEitherLoads(
        query: String,
        searchPhase: DataPhase,
        volumePhase: DataPhase,
        isPending: Bool
    ) {
        var state = BrowseFixtures.loadedState(SampleName.documents, items: [first])
        state.search.searchQuery = query
        state.search.searchPhase = searchPhase
        state.search.volumeSearch.phase = volumePhase

        #expect(state.isAnySearchLanePending == isPending)
    }
}
