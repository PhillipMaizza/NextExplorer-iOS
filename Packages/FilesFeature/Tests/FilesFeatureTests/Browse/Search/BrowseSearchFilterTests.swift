import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

/// The file type filter over search results: which categories are offered, how toggling narrows the
/// list, and when a selected category is dropped.
@Suite(.isolatedDependencies)
@MainActor
struct BrowseSearchFilterTests {
    private enum Constants {
        static let clip = SampleName.clipMP4
        static let clipTerm = "clip"
        static let letterTerm = "a"
    }

    private let image = SearchResultItem(name: TestFile.photo, path: "", kind: SearchResultItem.fileKind)
    private let document = SearchResultItem(name: SampleName.reportPDF, path: "", kind: SearchResultItem.fileKind)
    private let video = SearchResultItem(name: Constants.clip, path: "", kind: SearchResultItem.fileKind)

    private func searchingState(_ results: [SearchResultItem]) -> BrowseFeature.State {
        var state = BrowseFixtures.state("", title: TestFolder.files)
        state.search.searchQuery = Constants.letterTerm
        state.search.searchResults = IdentifiedArray(uniqueElements: results)
        return state
    }

    @Test("The categories offered are only the kinds present in the results, in display order")
    func availableCategoriesReflectOnlyTheKindsPresentInResults() {
        let state = searchingState([image, document, video])

        #expect(state.availableSearchCategories == [.image, .video, .document])
    }

    @Test("Toggling a category narrows the displayed results, and a second category adds to it")
    func togglingACategoryNarrowsTheDisplayedResults() async {
        let store = BrowseFixtures.store(searchingState([image, document, video]))

        await store.send(.search(.searchCategoryToggled(.image))) {
            $0.search.selectedSearchCategories = [.image]
        }
        #expect(store.state.displayedSearchResults?.map(\.id) == [image.id])

        await store.send(.search(.searchCategoryToggled(.video))) {
            $0.search.selectedSearchCategories = [.image, .video]
        }
        #expect(Set(store.state.displayedSearchResults?.map(\.id) ?? []) == [image.id, video.id])
    }

    @Test("Toggling the same category twice shows every result again")
    func togglingTheSameCategoryTwiceReturnsToAll() async {
        let store = BrowseFixtures.store(searchingState([image, document, video]))

        await store.send(.search(.searchCategoryToggled(.image))) {
            $0.search.selectedSearchCategories = [.image]
        }
        await store.send(.search(.searchCategoryToggled(.image))) {
            $0.search.selectedSearchCategories = []
        }
        #expect(store.state.displayedSearchResults?.count == 3)
    }

    @Test("Clearing the filter shows every result again")
    func clearingTheFilterResetsToAll() async {
        var state = searchingState([image, document, video])
        state.search.selectedSearchCategories = [.image]
        let store = BrowseFixtures.store(state)

        await store.send(.search(.searchFilterCleared)) {
            $0.search.selectedSearchCategories = []
        }
        #expect(store.state.displayedSearchResults?.count == 3)
    }

    @Test("Clearing the search query also clears the type filter")
    func clearingTheSearchQueryAlsoClearsTheTypeFilter() async {
        var state = searchingState([image, document])
        state.search.selectedSearchCategories = [.image]
        let store = BrowseFixtures.store(state)

        await store.send(.search(.searchQueryChanged(""))) {
            $0.search.searchQuery = ""
        }
        await store.receiveSearchStart {
            $0.search.searchResults = nil
            $0.search.selectedSearchCategories = []
        }
    }

    @Test("The instant pre-fill keeps a selected category the current folder lacks, and so does the server answer")
    func theInstantPreFillDoesNotDropASelectedCategoryTheCurrentFolderLacks() async {
        // The prefill only sees the current folder, so pruning the selection against it would
        // wrongly clear a category that the server's subtree contains and this folder does not.
        let videoHit = SearchResultItem(
            name: Constants.clip,
            path: TestSearch.deepHitPath,
            kind: SearchResultItem.fileKind
        )
        var state = BrowseFixtures.state(
            SampleName.photos,
            title: SampleName.photos,
            items: [BrowseFixtures.file(SampleName.reportPDF, in: SampleName.photos)]
        )
        state.search.selectedSearchCategories = [.video]
        let clock = TestClock()
        let store = BrowseFixtures.store(state) {
            $0.continuousClock = clock
            $0.filesClient.search = { _, _, _, _ in [videoHit] }
        }

        await store.send(.search(.searchQueryChanged(Constants.clipTerm))) {
            $0.search.searchQuery = Constants.clipTerm
        }
        await store.receiveSearchStart {
            $0.search.searchResults = []
            $0.search.searchPhase = .loading
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchAnsweredTerm = Constants.clipTerm
            $0.search.searchPhase = .loaded
            $0.search.searchResults = [videoHit]
        }
        #expect(store.state.selectedSearchCategories == [.video])
        #expect(store.state.displayedSearchResults?.map(\.id) == [videoHit.id])
    }

    @Test("A new result set drops the selected categories it no longer contains")
    func aNewResultSetPrunesSelectedCategoriesNoLongerPresent() async {
        var state = searchingState([image, video])
        state.search.selectedSearchCategories = [.image, .video]
        let store = BrowseFixtures.store(state)

        // Image and video are pruned instead of stranding the list on an empty, unofferable filter.
        await store.send(.search(.searchResultsResponse(.success([document]), term: Constants.letterTerm))) {
            $0.search.searchPhase = .loaded
            $0.search.searchAnsweredTerm = Constants.letterTerm
            $0.search.searchResults = [document]
            $0.search.selectedSearchCategories = []
        }
        #expect(store.state.availableSearchCategories == [.document])
        #expect(store.state.displayedSearchResults?.map(\.id) == [document.id])
    }
}
