import CoreModels
@testable import FilesSpotlight
import FilesSupport
import FolderPickerFeature
import Localization
import Testing
import TestUtils

@MainActor
struct SpotlightStatusTests {
    private enum Constants {
        static let query = "vacation"
        static let failureMessage = "Offline"
    }

    private let hit = SearchResultItem(
        name: SampleName.vacationJPG,
        path: SampleName.photos,
        kind: SearchResultItem.fileKind
    )

    private func state(
        query: String = Constants.query,
        phase: DataPhase = .idle,
        results: [SearchResultItem] = [],
        shortfall: SearchShortfall? = nil
    ) -> SpotlightFeature.State {
        var state = SpotlightFeature.State(serverURL: TestHost.serverURL, basePath: "")
        state.query = query
        state.phase = phase
        state.results = .init(uniqueElements: results)
        state.shortfall = shortfall
        return state
    }

    @Test
    func aQueryTooShortToSearchSaysSo() {
        #expect(state(query: TestSearch.shortTerm).statusText == SearchHint.tooShort)
    }

    @Test
    func idleSaysNothingAndShowsNoBody() {
        let idle = state()
        #expect(idle.statusText == nil)
        #expect(!idle.hasBody)
    }

    @Test
    func loadingSaysLoadingOnlyWhileThereIsNothingToList() {
        #expect(state(phase: .loading).statusText == L10n.Common.loading)
        #expect(state(phase: .loading, results: [hit]).statusText == nil)
    }

    @Test
    func aFailureShowsItsMessage() {
        #expect(state(phase: .failed(Constants.failureMessage)).statusText == Constants.failureMessage)
    }

    @Test
    func aLoadedSearchWithoutHitsNamesTheQuery() {
        let empty = state(phase: .loaded)
        #expect(empty.statusText == L10n.Browse.searchNoMatchesInFolder(Constants.query))
        #expect(empty.hasBody)
    }

    @Test
    func aLoadedSearchWithHitsAndNoShortfallHasABodyButNoStatus() {
        let listed = state(phase: .loaded, results: [hit])
        #expect(listed.statusText == nil)
        #expect(listed.hasBody)
    }

    @Test
    func aShortfallExplainsWhyTheListIsIncomplete() {
        let early = state(phase: .loaded, results: [hit], shortfall: .stoppedEarly)
        #expect(early.statusText == SearchShortfall.stoppedEarly.message)
    }
}
