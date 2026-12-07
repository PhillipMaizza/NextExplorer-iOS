import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Localization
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

        await store.send(.searchQueryChanged(TestSearch.term)) {
            $0.searchQuery = TestSearch.term
            $0.searchResults = []
            $0.searchPhase = .loading
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.searchResultsResponse) {
            $0.searchPhase = .failed(L10n.Browse.searchFailed)
        }
        #expect(store.state.searchFailureMessage == L10n.Browse.searchFailed)
        #expect(store.state.fileActionErrorMessage == nil)
    }

    @Test("Switching to Everywhere with a query already typed searches at once, without the typing wait")
    func changingScopeToEverywhereWithAnExistingQueryTriggersANetworkSearch() async {
        var state = BrowseFixtures.state()
        state.searchQuery = TestSearch.term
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

        await store.send(.searchScopeChanged(.everywhere)) {
            $0.searchScope = .everywhere
            $0.searchResults = []
            $0.searchPhase = .loading
        }
        await store.receive(\.searchResultsResponse) {
            $0.searchPhase = .loaded
            $0.searchAnsweredTerm = TestSearch.term
            $0.searchResults = [result]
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
            name: "alpha.txt",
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
        await store.send(.searchQueryChanged(Constants.zetas)) {
            $0.searchQuery = Constants.zetas
            $0.searchLimit = 100
            $0.searchPhase = .loading
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.searchResultsResponse) {
            $0.searchAnsweredTerm = Constants.zetas
            $0.searchPhase = .loaded
            $0.searchResults = [closest, content]
            $0.searchShortfall = .firstOnly(count: 100)
        }
    }

    @Test("The server's ranking is kept, Show more widens it without a debounce, and a new query starts over")
    func searchKeepsTheServerRankingAndShowMoreWidensIt() async {
        var state = BrowseFixtures.state()
        state.searchScope = .everywhere
        let ranked = rankedResults()
        let (closest, content, more) = (ranked.closest, ranked.content, ranked.more)
        let limits = LockIsolated<[Int?]>([])
        let clock = TestClock()
        let store = BrowseFixtures.store(state) {
            $0.continuousClock = clock
            installRankedSearch(&$0, ranked: ranked, limits: limits)
        }

        await store.send(.searchQueryChanged(Constants.zeta)) {
            $0.searchQuery = Constants.zeta
            $0.searchResults = []
            $0.searchPhase = .loading
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.searchResultsResponse) {
            $0.searchAnsweredTerm = Constants.zeta
            $0.searchPhase = .loaded
            $0.searchResults = [closest, content]
            $0.searchShortfall = .firstOnly(count: 100)
        }
        #expect(store.state.canShowMoreSearchResults)

        await store.send(.searchShowMoreTapped) {
            $0.searchLimit = 300
            $0.searchPhase = .loading
        }
        await store.receive(\.searchResultsResponse) {
            $0.searchAnsweredTerm = Constants.zeta
            $0.searchPhase = .loaded
            $0.searchResults = [closest, content, more]
            $0.searchShortfall = nil
        }
        #expect(limits.value == [100, 300])

        await searchAgainFromTheFirstStep(store, clock: clock, ranked: ranked)
        #expect(limits.value == [100, 300, 100])
    }

    @Test("A search that stopped at its time limit says so, and cannot be widened")
    func aSearchStoppedAtItsTimeLimitSaysSo() async {
        var state = BrowseFixtures.state()
        state.searchScope = .everywhere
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

        await store.send(.searchQueryChanged(TestSearch.term)) {
            $0.searchQuery = TestSearch.term
            $0.searchResults = []
            $0.searchPhase = .loading
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.searchResultsResponse) {
            $0.searchAnsweredTerm = TestSearch.term
            $0.searchPhase = .loaded
            $0.searchResults = [hit]
            $0.searchShortfall = .stoppedEarly
        }
        #expect(!store.state.canShowMoreSearchResults)
    }

    @Test("A one character term is flagged as too short to search, an empty one is not")
    func aTermTooShortForTheServerIsFlagged() {
        var state = BrowseFixtures.state()
        state.searchQuery = " p "
        #expect(state.isSearchTermTooShort)
        state.searchQuery = "pa"
        #expect(!state.isSearchTermTooShort)
        state.searchQuery = ""
        #expect(!state.isSearchTermTooShort)
    }

    @Test("Opening a folder from the results ends the search")
    func openingAFolderFromSearchEndsTheSearch() async {
        let result = SearchResultItem(name: Constants.payslips, path: "", kind: SearchResultItem.directoryKind)
        var state = BrowseFixtures.state()
        state.searchQuery = "pay"
        state.searchResults = [result]
        state.searchPhase = .loading
        let store = BrowseFixtures.store(state)

        await store.send(.searchResultTapped(result)) {
            $0.searchQuery = ""
            $0.searchResults = nil
            $0.searchPhase = .idle
        }
        await store.receive(.delegate(.openPath(path: "Payslips", title: "Payslips")))
    }

    @Test("A folder result at the root builds its path from an empty parent")
    func searchResultTappedOnADirectoryAtTheRootBuildsThePathFromAnEmptyParent() async {
        let store = BrowseFixtures.store()

        await store.send(.searchResultTapped(SearchResultItem(
            name: TestFolder.docs,
            path: "",
            kind: SearchResultItem.directoryKind
        )))
        await store.receive(.delegate(.openPath(path: TestFolder.docs, title: TestFolder.docs)))
    }

    @Test("A file result opens its preview as a tapped row, with the type taken from its name")
    func searchResultTappedOnAFileOpensThePreviewViaRowTapped() async {
        let store = BrowseFixtures.store()
        let opened = FileItem(
            name: SampleName.clipMP4,
            path: SampleName.media,
            dateModified: MockDate.date,
            size: 0,
            kind: TestKind.video
        )

        await store.send(.searchResultTapped(SearchResultItem(
            name: SampleName.clipMP4,
            path: SampleName.media,
            kind: SearchResultItem.fileKind
        ))) {
            $0.isPreviewOutsideListing = true
        }
        await store.receive(.rowTapped(opened)) {
            $0.previewItem = opened
        }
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

        await store.send(.searchResultTapped(SearchResultItem(
            name: SampleName.clipMP4,
            path: SampleName.media,
            kind: SearchResultItem.fileKind
        ))) {
            $0.isPreviewOutsideListing = true
        }
        await store.receive(.rowTapped(opened)) {
            $0.previewItem = opened
        }
    }
}
