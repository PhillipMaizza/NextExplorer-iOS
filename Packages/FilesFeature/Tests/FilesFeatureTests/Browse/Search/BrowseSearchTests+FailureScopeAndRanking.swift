import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
@testable import FilesPreview
import FilesSupportTestSupport
import Foundation
import Localization
import NXTFoundation
import Testing
import TestUtils

extension BrowseSearchTests {
    @Test("A failed search says so with Retry instead of looking like no matches")
    func aFailedSearchSaysSoInsteadOfLookingLikeNoMatches() async {
        let clock = TestClock()
        let store = BrowseFixtures.store {
            $0.continuousClock = clock
            $0.filesClient.search = { _, _, _, _ in throw FilesClientError.rateLimited }
        }

        await store.send(.search(.searchQueryChanged(TestSearch.term))) {
            $0.search.searchQuery = TestSearch.term
        }
        await store.receiveSearchStart {
            $0.search.searchResults = []
            $0.search.searchPhase = .loading
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchPhase = .failed(L10n.Browse.searchFailed)
        }
        #expect(store.state.searchFailureMessage == L10n.Browse.searchFailed)
        #expect(store.state.fileActionErrorMessage == nil)
    }

    @Test("Switching to Everywhere with a query already typed searches at once, without the typing wait")
    func changingScopeToEverywhereWithAnExistingQueryTriggersANetworkSearch() async {
        var state = BrowseFixtures.state()
        state.search.searchQuery = TestSearch.term
        let result = SearchResultItem(
            name: SampleName.vacationJPG,
            path: SampleName.photos,
            kind: SearchResultItem.fileKind
        )
        let clock = TestClock()
        let store = BrowseFixtures.store(state) {
            $0.continuousClock = clock
            $0.filesClient.search = { _, _, _, _ in [result] }
        }

        await store.send(.search(.searchScopeChanged(.everywhere))) {
            $0.search.searchScope = .everywhere
        }
        await store.receiveSearchStart {
            $0.search.searchResults = []
            $0.search.searchPhase = .loading
        }
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchPhase = .loaded
            $0.search.searchAnsweredTerm = TestSearch.term
            $0.search.searchAnsweredScope = .everywhere
            $0.search.searchResults = [result]
        }
    }

    @Test("A search that fails after the scope changed drops the answer of the scope before")
    func aFailedSearchInAnotherScopeDropsTheEarlierAnswer() async {
        var state = BrowseFixtures.state(TestFolder.docs)
        let result = SearchResultItem(
            name: SampleName.vacationJPG,
            path: SampleName.photos,
            kind: SearchResultItem.fileKind
        )
        state.search.searchQuery = TestSearch.term
        let answer = SearchPage(items: [result])
        let fails = LockIsolated(false)
        let store = BrowseFixtures.store(state) {
            $0.continuousClock = TestClock()
            $0.filesClient.search = { _, _, _, _ in
                if fails.value {
                    throw FilesClientError.rateLimited
                }
                return answer
            }
        }
        await store.send(.search(.searchScopeChanged(.everywhere))) { $0.search.searchScope = .everywhere }
        await store.receiveSearchStart {
            $0.search.searchResults = []
            $0.search.searchPhase = .loading
        }
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchPhase = .loaded
            $0.search.searchAnsweredTerm = TestSearch.term
            $0.search.searchAnsweredScope = .everywhere
            $0.search.searchResults = [result]
        }

        fails.setValue(true)
        await store.send(.search(.searchScopeChanged(.thisFolder))) { $0.search.searchScope = .thisFolder }
        await store.receiveSearchStart { $0.search.searchPhase = .loading }
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchPhase = .failed(L10n.Browse.searchFailed)
            $0.search.searchAnsweredTerm = nil
            $0.search.searchResults = []
        }
    }

    struct RankedResults {
        let closest: SearchResultItem
        let content: SearchResultItem
        let more: SearchResultItem
    }

    func rankedResults() -> RankedResults {
        let closest = SearchResultItem(
            name: Constants.zeta,
            path: "",
            kind: SearchResultItem.directoryKind,
            isNameMatch: true
        )
        let content = SearchResultItem(
            name: TestFile.alphaText,
            path: TestFolder.docs,
            kind: SearchResultItem.fileKind,
            matchLine: Constants.zeta,
            matchLineNumber: 3,
            isContentMatch: true
        )
        let more = SearchResultItem(
            name: "beta.txt",
            path: TestFolder.docs,
            kind: SearchResultItem.fileKind,
            isContentMatch: true
        )
        return RankedResults(closest: closest, content: content, more: more)
    }

    func installRankedSearch(_ deps: inout DependencyValues, ranked: RankedResults, limits: LockIsolated<[Int?]>) {
        deps.filesClient.search = { _, _, _, limit in
            limits.withValue { $0.append(limit) }
            return limit == 100
                ? SearchPage(items: [ranked.closest, ranked.content], isComplete: false, limit: 100)
                : SearchPage(items: [ranked.closest, ranked.content, ranked.more], limit: 300)
        }
    }

    func searchAgainFromTheFirstStep(
        _ store: TestStoreOf<BrowseFeature>,
        clock: TestClock<Duration>,
        ranked: RankedResults
    ) async {
        let (closest, content) = (ranked.closest, ranked.content)
        await store.send(.search(.searchQueryChanged(Constants.zetas))) {
            $0.search.searchQuery = Constants.zetas
            $0.search.searchLimit = 100
        }
        await store.receiveSearchStart {
            $0.search.searchPhase = .loading
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchAnsweredTerm = Constants.zetas
            $0.search.searchPhase = .loaded
            $0.search.searchResults = [closest, content]
            $0.search.searchShortfall = .firstOnly(count: 100)
        }
    }

    @Test("The server's ranking is kept, Show more widens it without a debounce, and a new query starts over")
    func searchKeepsTheServerRankingAndShowMoreWidensIt() async {
        var state = BrowseFixtures.state()
        state.search.searchScope = .everywhere
        let ranked = rankedResults()
        let (closest, content, more) = (ranked.closest, ranked.content, ranked.more)
        let limits = LockIsolated<[Int?]>([])
        let clock = TestClock()
        let store = BrowseFixtures.store(state) {
            $0.continuousClock = clock
            installRankedSearch(&$0, ranked: ranked, limits: limits)
        }

        await store.send(.search(.searchQueryChanged(Constants.zeta))) {
            $0.search.searchQuery = Constants.zeta
        }
        await store.receiveSearchStart {
            $0.search.searchResults = []
            $0.search.searchPhase = .loading
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchAnsweredTerm = Constants.zeta
            $0.search.searchAnsweredScope = .everywhere
            $0.search.searchPhase = .loaded
            $0.search.searchResults = [closest, content]
            $0.search.searchShortfall = .firstOnly(count: 100)
        }
        #expect(store.state.canShowMoreSearchResults)

        await store.send(.search(.searchShowMoreButtonTapped)) {
            $0.search.searchLimit = 300
            $0.search.searchPhase = .loading
        }
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchAnsweredTerm = Constants.zeta
            $0.search.searchPhase = .loaded
            $0.search.searchResults = [closest, content, more]
            $0.search.searchShortfall = nil
        }
        #expect(limits.value == [100, 300])

        await searchAgainFromTheFirstStep(store, clock: clock, ranked: ranked)
        #expect(limits.value == [100, 300, 100])
    }

    @Test("A search that stopped at its time limit says so, and cannot be widened")
    func aSearchStoppedAtItsTimeLimitSaysSo() async {
        var state = BrowseFixtures.state()
        state.search.searchScope = .everywhere
        let hit = SearchResultItem(
            name: SampleName.vacationJPG,
            path: SampleName.photos,
            kind: SearchResultItem.fileKind,
            isNameMatch: true
        )
        let clock = TestClock()
        let store = BrowseFixtures.store(state) {
            $0.continuousClock = clock
            $0.filesClient.search = { _, _, _, _ in SearchPage(
                items: [hit],
                isTruncated: true,
                isComplete: true,
                limit: 100
            ) }
        }

        await store.send(.search(.searchQueryChanged(TestSearch.term))) {
            $0.search.searchQuery = TestSearch.term
        }
        await store.receiveSearchStart {
            $0.search.searchResults = []
            $0.search.searchPhase = .loading
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchAnsweredTerm = TestSearch.term
            $0.search.searchAnsweredScope = .everywhere
            $0.search.searchPhase = .loaded
            $0.search.searchResults = [hit]
            $0.search.searchShortfall = .stoppedEarly
        }
        #expect(!store.state.canShowMoreSearchResults)
    }

    @Test("The short term hint shows over results only: with none, the no matches guide says it")
    func theShortTermHintNeedsResults() {
        var state = BrowseFixtures.loadedState(items: [BrowseFixtures.folder(SampleName.photos)])
        state.search.searchQuery = "P"
        state.search.searchResults = []
        #expect(!state.isTooShortHintOverResults)

        state.search.searchResults = [SearchResultItem(
            name: SampleName.photos,
            path: "",
            kind: SearchResultItem.fileKind,
            isNameMatch: true
        )]
        #expect(state.isTooShortHintOverResults)

        state.search.searchQuery = SampleName.photos
        #expect(!state.isTooShortHintOverResults)
    }

    @Test("A one character term is flagged as too short to search, an empty one is not")
    func aTermTooShortForTheServerIsFlagged() {
        var state = BrowseFixtures.state()
        state.search.searchQuery = " p "
        #expect(state.isSearchTermTooShort)
        state.search.searchQuery = "pa"
        #expect(!state.isSearchTermTooShort)
        state.search.searchQuery = ""
        #expect(!state.isSearchTermTooShort)
    }

    @Test("Opening a folder from the results ends the search")
    func openingAFolderFromSearchEndsTheSearch() async {
        let result = SearchResultItem(name: TestFolder.payslips, path: "", kind: SearchResultItem.directoryKind)
        var state = BrowseFixtures.state()
        state.search.searchQuery = "pay"
        state.search.searchResults = [result]
        state.search.searchPhase = .loading
        let store = BrowseFixtures.store(state)

        await store.send(.searchResultButtonTapped(result))
        await store.receive(\.search.queryCleared) {
            $0.search.searchQuery = ""
            $0.search.searchResults = nil
            $0.search.searchPhase = .idle
        }
        await store.receive(.delegate(.openPath(path: TestFolder.payslips, title: TestFolder.payslips)))
    }

    @Test("A file result that is kept offline opens as that copy, so the pinned file serves it first")
    func searchResultTappedOnAPinnedFileOpensItWithThePinnedCopysOwnMetadata() async {
        let pinnedDate = MockDate.date.addingTimeInterval(-3_600)
        let pinnedSize: Int64 = 4_096
        let pinnedPath = "\(SampleName.media)/\(SampleName.clipMP4)"
        let offline = OfflineFileStore.inMemory(
            copyMetadata: [pinnedPath: OfflineCopyMetadata(dateModified: pinnedDate, size: pinnedSize)]
        )
        let store = BrowseFixtures.store { $0.offlineFileStore = offline }
        let opened = FileItem(
            name: SampleName.clipMP4,
            path: SampleName.media,
            dateModified: pinnedDate,
            size: pinnedSize,
            kind: TestKind.video
        )

        await store.send(.searchResultButtonTapped(SearchResultItem(
            name: SampleName.clipMP4,
            path: SampleName.media,
            kind: SearchResultItem.fileKind
        )))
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
