import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseSearchFeatureTests {
    private let hit = SearchResultItem(
        name: SampleName.vacationJPG,
        path: TestFolder.docs,
        kind: SearchResultItem.fileKind
    )

    private func state(in directoryPath: String = TestFolder.docs) -> BrowseSearchFeature.State {
        BrowseSearchFeature.State(
            serverURL: BrowseTestSupport.serverURL,
            cacheScope: TestID.name(),
            directoryPath: directoryPath
        )
    }

    @Test("A typed term waits out the debounce, then the server's answer replaces the instant matches")
    func typingAsksTheServerAfterTheDebounce() async {
        let clock = TestClock()
        let queries = LockIsolated<[String]>([])
        let store = TestStore(initialState: state()) { BrowseSearchFeature() } withDependencies: {
            $0.continuousClock = clock
            $0.filesClient.search = { _, _, query, _ in
                queries.withValue { $0.append(query) }
                return [hit]
            }
        }

        await store.send(.searchQueryChanged(TestSearch.term)) {
            $0.searchQuery = TestSearch.term
        }
        await store.receive(\.delegate.inputsWanted)
        await store.send(.inputsProvided(BrowseSearchFeature.Inputs(), start: .typed)) {
            $0.searchResults = []
            $0.searchPhase = .loading
        }
        await clock.advance(by: TestSearchTiming.justBeforeDebounce)
        #expect(queries.value.isEmpty)

        await clock.advance(by: TestSearchTiming.lastMoment)
        await store.receive(\.searchResultsResponse) {
            $0.searchPhase = .loaded
            $0.searchResults = [hit]
            $0.searchAnsweredTerm = TestSearch.term
        }
        #expect(queries.value == [TestSearch.term])
    }

    @Test("An answer for a term no longer typed changes nothing once the search has settled")
    func aStaleAnswerIsDropped() async {
        var initial = state()
        initial.searchQuery = TestSearch.longerTerm
        initial.searchPhase = .loaded
        let store = TestStore(initialState: initial) { BrowseSearchFeature() }

        await store.send(.searchResultsResponse(.success([hit]), term: TestSearch.term))
    }

    @Test("Emptying the term clears the results, the filter and the scope")
    func emptyingTheTermClearsTheSearch() async {
        var initial = state()
        initial.searchQuery = TestSearch.term
        initial.searchScope = .everywhere
        initial.searchResults = [hit]
        initial.searchAnsweredTerm = TestSearch.term
        initial.searchPhase = .loaded
        initial.selectedSearchCategories = [.image]
        let store = TestStore(initialState: initial) { BrowseSearchFeature() }

        await store.send(.searchQueryChanged("")) {
            $0.searchQuery = ""
        }
        await store.receive(\.delegate.inputsWanted)
        await store.send(.inputsProvided(BrowseSearchFeature.Inputs(), start: .typed)) {
            $0.searchScope = .thisFolder
            $0.searchResults = nil
            $0.searchAnsweredTerm = nil
            $0.searchPhase = .idle
            $0.selectedSearchCategories = []
        }
    }

    @Test("With no results there is nothing to find on the device, so the marks clear at once")
    func noResultsClearTheOnDeviceMarks() async {
        var initial = state()
        initial.searchOnDeviceIDs = [hit.id]
        let store = TestStore(initialState: initial) { BrowseSearchFeature() }

        await store.send(.searchOnDeviceInputsChanged) {
            $0.searchOnDeviceIDs = []
        }
    }

    @Test("A server without volumes answers the volume lane with nothing rather than an error")
    func missingVolumesAreAnEmptyLane() async {
        var initial = state(in: PersonalSpace.rootPath)
        initial.searchQuery = TestSearch.term
        initial.searchScope = .everywhere
        initial.volumeSearch.phase = .loading
        let store = TestStore(initialState: initial) { BrowseSearchFeature() }

        await store.send(.searchVolumesResponse(.failure(.forbidden(message: nil)), term: TestSearch.term)) {
            $0.volumeSearch.phase = .loaded
        }
    }

    @Test("The screen drops, renames and marks hits without a server call")
    func theScreenEditsHitsInPlace() async {
        let renamed = BrowseFixtures.file(SampleName.notesText, in: TestFolder.docs)
        let renamedHit = SearchResultItem(
            name: SampleName.notesText,
            path: TestFolder.docs,
            kind: SearchResultItem.fileKind
        )
        let other = SearchResultItem(name: SampleName.reportPDF, path: TestFolder.docs, kind: SearchResultItem.fileKind)
        var initial = state()
        initial.searchResults = [hit, other]
        initial.elsewhereResults = [hit]
        initial.searchOnDeviceIDs = [hit.id]
        let store = TestStore(initialState: initial) { BrowseSearchFeature() }

        await store.send(.onDeviceMarked(other.id)) {
            $0.searchOnDeviceIDs = [hit.id, other.id]
        }
        await store.send(.hitRenamed(from: hit.id, to: renamed)) {
            $0.searchResults = [renamedHit, other]
            $0.elsewhereResults = [renamedHit]
            $0.searchOnDeviceIDs = [renamed.id, other.id]
        }
        await store.send(.onDeviceTakenOff(paths: [other.id])) {
            $0.searchOnDeviceIDs = [renamed.id]
        }
        await store.send(.resultsDropped([renamed.id, other.id])) {
            $0.searchResults = []
            $0.elsewhereResults = []
            $0.searchOnDeviceIDs = []
        }
    }

    @Test("A listing that lands refreshes the instant matches from the rows it carries, not a server answer")
    func aListingRefreshesTheInstantMatches() async {
        var initial = state()
        initial.searchQuery = TestSearch.term
        initial.searchResults = []
        let listed = BrowseFixtures.file(SampleName.vacationJPG, in: TestFolder.docs)
        let inputs = BrowseSearchFeature.Inputs(items: [listed])
        let store = TestStore(initialState: initial) { BrowseSearchFeature() }

        await store.send(.listingChanged(inputs)) {
            $0.inputs = inputs
            $0.searchResults = [hit]
        }
    }
}
