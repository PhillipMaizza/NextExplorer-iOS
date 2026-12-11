import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SearchInspectorTests {
    private let hit = SearchResultItem(
        name: SampleName.reportPDF,
        path: TestFolder.docs,
        kind: SearchResultItem.fileKind,
        matchLine: TestSearch.term,
        matchLineNumber: 1,
        isNameMatch: true,
        isContentMatch: true
    )
    private let report = BrowseFixtures.file(SampleName.reportPDF, in: TestFolder.docs, size: TestFile.byteCount)

    private func searching(in path: String = TestFolder.docs) -> BrowseFeature.State {
        var state = BrowseFixtures.state(path, title: path, items: [report])
        state.searchQuery = TestSearch.term
        state.searchResults = [hit]
        return state
    }

    private func metadata(of item: FileItem) -> FileMetadata {
        FileMetadata(
            path: item.id,
            name: item.name,
            kind: item.kind,
            size: item.size,
            dateModified: MockDate.date,
            dateCreated: MockDate.date
        )
    }

    @Test("Get Info while searching shows the placeholder, and again closes it", arguments: ["", TestFolder.docs])
    func getInfoWhileSearchingShowsThePlaceholder(path: String) async {
        var state = searching(in: path)
        state.selectedItemIDs = [report.id]
        let store = BrowseFixtures.store(state)

        await store.send(.infoSelectionTapped) {
            $0.infoSource = .search(nil)
        }
        #expect(store.state.isInspectorOpen)
        await store.send(.infoSelectionTapped)
        await store.receive(\.inspector.infoDismissed) {
            $0.infoSource = .browse
        }
    }

    @Test("Inspecting a hit loads its info, takes the file's real size and remembers the hit")
    func inspectingAHitLoadsItsInfo() async {
        let hitMetadata = metadata(of: report)
        var state = searching()
        state.infoSource = .search(nil)
        let store = BrowseFixtures.store(state) {
            $0.filesClient.fetchMetadata = { _, _ in hitMetadata }
        }

        await store.send(.searchResultInspected(hit)) {
            $0.infoSource = .search(hit)
            $0.infoItem = hit.actionItem
            $0.infoPhase = .loading
        }
        await store.receive(\.inspector.infoMetadataResponse.success) {
            $0.infoPhase = .loaded
            $0.infoMetadata = hitMetadata
            $0.infoItem = FileItem(
                name: hit.name,
                path: hit.path,
                dateModified: MockDate.date,
                size: report.size,
                kind: hit.actionItem.kind
            )
        }
        #expect(store.state.inspectedSearchResult == hit)
    }

    @Test("Get Info on a row that is also a hit keeps the hit for the inspector")
    func getInfoOnARowThatIsAHitKeepsTheHit() async {
        let reportMetadata = metadata(of: report)
        let store = BrowseFixtures.store(searching()) {
            $0.filesClient.fetchMetadata = { _, _ in reportMetadata }
        }
        #expect(hit.id == report.id)

        await store.send(.inspector(.infoTapped(report))) {
            $0.infoSource = .search(hit)
            $0.infoItem = report
            $0.infoPhase = .loading
        }
        await store.receive(\.inspector.infoMetadataResponse.success) {
            $0.infoPhase = .loaded
            $0.infoMetadata = reportMetadata
        }
    }

    @Test("A hit is never inspected once the search has ended")
    func aHitIsNotInspectedAfterTheSearch() async {
        let store = BrowseFixtures.store(BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs, items: [report]))
        await store.send(.searchResultInspected(hit))
    }

    @Test("Clearing the search closes a search inspector", arguments: [true, false])
    func clearingTheSearchClosesASearchInspector(isInspectingHit: Bool) async {
        var state = searching()
        state.infoSource = .search(isInspectingHit ? hit : nil)
        state.infoItem = isInspectingHit ? hit.actionItem : nil
        state.infoPhase = isInspectingHit ? .loaded : .idle
        let store = BrowseFixtures.store(state)

        await store.send(.search(.searchQueryChanged(""))) {
            $0.searchQuery = ""
            $0.searchResults = nil
            $0.infoSource = .browse
            $0.infoItem = nil
            $0.infoPhase = .idle
        }
        #expect(!store.state.isInspectorOpen)
    }

    @Test("Clearing the search keeps an inspector opened on a folder row")
    func clearingTheSearchKeepsABrowseInspector() async {
        var state = searching()
        state.infoItem = report
        state.infoPhase = .loaded
        let store = BrowseFixtures.store(state)

        await store.send(.search(.searchQueryChanged(""))) {
            $0.searchQuery = ""
            $0.searchResults = nil
        }
        #expect(store.state.infoItem == report)
    }

    @Test("Starting a search closes an inspector opened on a row")
    func startingASearchClosesTheInspector() async {
        let clock = TestClock()
        let deepHit = BrowseFixtures.deepSearchHit
        var state = BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs, items: [report])
        state.infoItem = report
        state.infoPhase = .loaded
        let store = BrowseFixtures.store(state) {
            $0.continuousClock = clock
            $0.filesClient.search = { _, _, _, _ in [deepHit] }
        }

        await store.send(.search(.searchQueryChanged(TestSearch.term))) {
            $0.searchQuery = TestSearch.term
            $0.searchResults = []
            $0.searchPhase = .loading
            $0.infoItem = nil
            $0.infoPhase = .idle
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.searchAnsweredTerm = TestSearch.term
            $0.searchPhase = .loaded
            $0.searchResults = [deepHit]
        }
    }
}
