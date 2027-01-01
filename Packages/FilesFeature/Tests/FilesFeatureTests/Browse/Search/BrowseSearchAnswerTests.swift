import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
@testable import FilesFeature
import FilesSupport
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

/// What Browse shows while a search answers: an earlier answer stays until the newer term's
/// arrives, the instant matches stand in when there is none, and a failure is said with Retry.
@Suite(.isolatedDependencies)
@MainActor
struct BrowseSearchAnswerTests {
    private enum Constants {
        static let serverError = 500
        static let docsPDFGlob = "Docs/*.pdf"
        static let docsPDF = TestPath.docsAPDF
        static let lookalikePDF = "Docsy/a.pdf"
        static let refreshedName = "vacation-3.jpg"
    }

    private let photo = BrowseFixtures.file(SampleName.vacationJPG, in: SampleName.photos)
    private let deepHit = BrowseFixtures.deepSearchHit
    private let newerHit = SearchResultItem(
        name: Constants.refreshedName,
        path: SampleName.photos,
        kind: SearchResultItem.fileKind,
        isNameMatch: true
    )

    private var photoMatch: SearchResultItem {
        SearchResultItem(name: SampleName.vacationJPG, path: SampleName.photos, kind: SearchResultItem.fileKind)
    }

    /// The photos folder, loaded with `photo`, showing the server's answer `deepHit` to `term`.
    private func answeredState(answer: [SearchResultItem]? = nil) -> BrowseFeature.State {
        var state = BrowseFixtures.state(SampleName.photos, title: SampleName.photos, items: [photo])
        state.phase = .loaded
        state.search.searchQuery = TestSearch.term
        state.search.searchResults = IdentifiedArray(uniqueElements: answer ?? [deepHit])
        state.search.searchAnsweredTerm = TestSearch.term
        state.search.searchPhase = .loaded
        return state
    }

    private func store(
        _ state: BrowseFeature.State,
        clock: TestClock<Duration>,
        answer: @escaping @Sendable (String) throws -> SearchPage
    ) -> TestStoreOf<BrowseFeature> {
        BrowseFixtures.store(state) {
            $0.continuousClock = clock
            $0.filesClient.search = { _, _, query, _ in try answer(query) }
        }
    }

    @Test("A newer term keeps the earlier answer on screen until its own arrives")
    func aNewerTermKeepsTheEarlierAnswer() async {
        let clock = TestClock()
        let newerHit = newerHit
        let store = store(answeredState(), clock: clock) { _ in [newerHit] }

        await store.send(.search(.searchQueryChanged(TestSearch.longerTerm))) {
            $0.search.searchQuery = TestSearch.longerTerm
        }
        await store.receiveSearchStart {
            $0.search.searchPhase = .loading
        }
        #expect(store.state.searchResults == [deepHit])
        #expect(store.state.isSearchPending)

        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchPhase = .loaded
            $0.search.searchResults = [newerHit]
            $0.search.searchAnsweredTerm = TestSearch.longerTerm
        }
    }

    @Test("An earlier answer that found nothing gives way to the newer term's instant matches")
    func anEmptyEarlierAnswerGivesWayToInstantMatches() async {
        let clock = TestClock()
        let store = store(answeredState(answer: []), clock: clock) { _ in [] }

        await store.send(.search(.searchQueryChanged(TestSearch.longerTerm))) {
            $0.search.searchQuery = TestSearch.longerTerm
        }
        await store.receiveSearchStart {
            $0.search.searchPhase = .loading
            $0.search.searchResults = [photoMatch]
            $0.search.searchAnsweredTerm = nil
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchPhase = .loaded
            $0.search.searchResults = []
            $0.search.searchAnsweredTerm = TestSearch.longerTerm
            #if os(macOS)
                $0.search.elsewherePhase = .loading
            #endif
        }
        #if os(macOS)
            await store.receive(\.search.searchElsewhereResponse) {
                $0.search.elsewherePhase = .loaded
            }
        #endif
    }

    @Test("Shortening the term below what the server searches swaps the answer for the instant matches")
    func aShortTermSwapsTheAnswerForInstantMatches() async {
        let store = store(answeredState(), clock: TestClock()) { _ in [] }

        await store.send(.search(.searchQueryChanged(TestSearch.shortTerm))) {
            $0.search.searchQuery = TestSearch.shortTerm
        }
        await store.receiveSearchStart {
            $0.search.searchPhase = .idle
            $0.search.searchResults = [photoMatch]
            $0.search.searchAnsweredTerm = nil
        }
        await store.receive(\.search.searchSavedItemsLoaded) {
            $0.search.searchSavedItems = [:]
        }
    }

    @Test("A failure for a newer term drops the earlier answer for its instant matches and offers Retry")
    func aFailureForANewerTermDropsTheEarlierAnswer() async {
        let clock = TestClock()
        var state = answeredState()
        state.search.searchShortfall = .firstOnly(count: 100)
        let store = store(state, clock: clock) { _ in throw FilesClientError.server(statusCode: Constants.serverError) }

        await store.send(.search(.searchQueryChanged(TestSearch.longerTerm))) {
            $0.search.searchQuery = TestSearch.longerTerm
        }
        await store.receiveSearchStart {
            $0.search.searchPhase = .loading
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchPhase = .failed(L10n.Browse.searchFailed)
            $0.search.searchResults = [photoMatch]
            $0.search.searchAnsweredTerm = nil
            $0.search.searchShortfall = nil
        }
        #expect(store.state.searchFailureMessage == L10n.Browse.searchFailed)
    }

    @Test("A failed refresh keeps this term's own answer on screen and says it failed")
    func aFailedRefreshKeepsTheAnswer() async {
        let store = store(answeredState(), clock: TestClock()) { _ in
            throw FilesClientError.server(statusCode: Constants.serverError)
        }

        await store.send(.search(.searchRetryButtonTapped)) {
            $0.search.searchPhase = .loading
        }
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchPhase = .failed(L10n.Browse.searchFailed)
        }
        #expect(store.state.searchResults == [deepHit])
    }

    @Test("Retry asks again at once, and an answer clears the failure")
    func retryAsksAgainAtOnce() async {
        var state = answeredState()
        state.search.searchPhase = .failed(L10n.Browse.searchFailed)
        let newerHit = newerHit
        let store = store(state, clock: TestClock()) { _ in [newerHit] }

        await store.send(.search(.searchRetryButtonTapped)) {
            $0.search.searchPhase = .loading
        }
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchPhase = .loaded
            $0.search.searchResults = [newerHit]
        }
        #expect(store.state.searchFailureMessage == nil)
    }

    @Test("A session that expired during a search says so instead of blaming the connection")
    func anExpiredSessionSaysSo() async {
        let clock = TestClock()
        let store = store(answeredState(), clock: clock) { _ in throw FilesClientError.sessionExpired }

        await store.send(.search(.searchRetryButtonTapped)) {
            $0.search.searchPhase = .loading
        }
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchPhase = .failed(FilesClientError.sessionExpired.userMessage)
        }
    }

    @Test("Clearing the search after a failure forgets it")
    func clearingTheSearchForgetsTheFailure() async {
        var state = answeredState()
        state.search.searchPhase = .failed(L10n.Browse.searchFailed)
        let store = store(state, clock: TestClock()) { _ in [] }

        await store.send(.search(.searchQueryChanged(""))) {
            $0.search.searchQuery = ""
        }
        await store.receiveSearchStart {
            $0.search.searchPhase = .idle
            $0.search.searchResults = nil
            $0.search.searchAnsweredTerm = nil
        }
        #expect(store.state.searchFailureMessage == nil)
    }

    @Test("The footer says a failure first, then a short term, then a partial answer")
    func theFooterSaysTheFailureFirst() {
        #expect(SearchStatusFooter.message(
            failure: L10n.Browse.searchFailed,
            isTooShort: true,
            shortfall: .stoppedEarly
        ) == L10n.Browse.searchFailed)
        let tooShort = SearchStatusFooter.message(isTooShort: true, shortfall: .stoppedEarly)
        #expect(tooShort == SearchStatusFooter.tooShortMessage)
        let stopped = SearchStatusFooter.message(isTooShort: false, shortfall: .stoppedEarly)
        #expect(stopped == L10n.Browse.searchStoppedEarly)
        #expect(SearchStatusFooter.message(isTooShort: false, shortfall: nil) == nil)
    }

    // MARK: Instant matches in the server's order

    private func reportsState(
        _ path: String = TestFolder.docs,
        scope: BrowseFeature.SearchScope = .thisFolder
    ) -> BrowseFeature.State {
        var state = BrowseFixtures.state(path, title: path, items: [
            BrowseFixtures.file(TestSearch.rankContainsFile, in: path),
            BrowseFixtures.file(TestSearch.rankPrefixFile, in: path),
            BrowseFixtures.folder(TestSearch.rankPrefixFolder, in: path),
            BrowseFixtures.file(SampleName.notesText, in: path),
        ])
        state.phase = .loaded
        state.search.searchScope = scope
        return state
    }

    private func instantIDs(_ query: String, in state: BrowseFeature.State) -> [String] {
        var child = state.search
        child.inputs = state.searchInputs
        return BrowseSearchFeature.instantMatches(child, query: query).map(\.id)
    }

    @Test("The instant matches come in the server's order, closest and shortest first, not folders first")
    func instantMatchesAreRankedLikeTheServer() {
        #expect(instantIDs(TestSearch.rankTerm, in: reportsState()) == [
            "Docs/Rapports",
            "Docs/rapport.pdf",
            "Docs/vieux-rapport.pdf",
        ])
    }

    @Test("A shape finds the instant matches it fits, a path shape by the path below the search's folder")
    func instantMatchesFollowShapes() {
        #expect(instantIDs(TestSearch.pdfGlob, in: reportsState()) == ["Docs/rapport.pdf", "Docs/vieux-rapport.pdf"])
        // Searching this folder, a file's path below it is just its name.
        #expect(instantIDs(Constants.docsPDFGlob, in: reportsState()).isEmpty)
        // Searching everywhere, it is the whole path.
        #expect(instantIDs(Constants.docsPDFGlob, in: reportsState(scope: .everywhere)) == [
            "Docs/rapport.pdf",
            "Docs/vieux-rapport.pdf",
        ])
    }

    @Test("Searching everywhere from My Files matches its files at once, since it asks My Files too")
    func everywhereFromMyFilesInstantMatches() {
        let myFiles = reportsState(PersonalSpace.rootPath, scope: .everywhere)
        #expect(instantIDs(TestSearch.rankTerm, in: myFiles).count == 3)
        #expect(instantIDs(TestSearch.rankTerm, in: reportsState(PersonalSpace.rootPath)).count == 3)
    }

    @Test("A path below a folder is what follows it, and the whole path below the root")
    func aPathBelowAFolder() {
        #expect(SavedSearch.relativePath(Constants.docsPDF, below: TestFolder.docs) == "a.pdf")
        #expect(SavedSearch.relativePath(Constants.docsPDF, below: "") == TestPath.docsAPDF)
        #expect(SavedSearch.relativePath(Constants.lookalikePDF, below: TestFolder.docs) == "Docsy/a.pdf")
    }
}
