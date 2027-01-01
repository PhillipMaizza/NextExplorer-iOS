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

@Suite(.isolatedDependencies)
@MainActor
struct SearchMyFilesAndVolumesTests {
    private enum Constants {
        static let query = "plan"
        static let volumeFolder = "Files/Docs"
    }

    private let myHit = SearchResultItem(
        name: TestFile.tripPlanText,
        path: TestPath.personalSpace,
        kind: "file",
        isNameMatch: true
    )
    private let volumeHit = SearchResultItem(
        name: TestFile.projectPlanPDF,
        path: TestFolder.files,
        kind: "file",
        isNameMatch: true
    )
    private let volumeFolderHit = SearchResultItem(
        name: "Floor plans",
        path: TestFolder.files,
        kind: "dir",
        isNameMatch: true
    )

    private struct Asked: Equatable {
        let path: String
        let limit: Int?
    }

    private func store(
        _ path: String,
        clock: TestClock<Duration>,
        asked: LockIsolated<[Asked]>,
        volumesGate: AsyncGate? = nil,
        volumes: @escaping @Sendable () throws -> SearchPage
    ) -> TestStoreOf<BrowseFeature> {
        var state = BrowseFixtures.state(path)
        state.search.searchScope = .everywhere
        let myHit = myHit
        return BrowseFixtures.store(state) {
            $0.continuousClock = clock
            $0.filesClient.search = { _, path, _, limit in
                asked.withValue { $0.append(Asked(path: path, limit: limit)) }
                guard path.isEmpty else { return [myHit] }
                try await volumesGate?.wait()
                return try volumes()
            }
        }
    }

    private func typeQuery(_ store: TestStoreOf<BrowseFeature>, splits: Bool) async {
        await store.send(.search(.searchQueryChanged(Constants.query))) {
            $0.search.searchQuery = Constants.query
        }
        await store.receiveSearchStart {
            $0.search.searchResults = []
            $0.search.searchPhase = .loading
            if splits {
                $0.search.volumeSearch.phase = .loading
            }
        }
    }

    @Test("From My Files, Everywhere asks My Files and the volumes, each answer in its own section")
    func myFilesAsksBothLanes() async {
        let clock = TestClock()
        let asked = LockIsolated<[Asked]>([])
        let gate = AsyncGate()
        let volumes = [volumeHit]
        let store = store(TestPath.personalDocs, clock: clock, asked: asked, volumesGate: gate) {
            SearchPage(items: volumes)
        }

        await typeQuery(store, splits: true)
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchPhase = .loaded
            $0.search.searchResults = [myHit]
            $0.search.searchAnsweredTerm = Constants.query
            $0.search.searchAnsweredScope = .everywhere
        }
        gate.open()
        await store.receive(\.search.searchVolumesResponse) {
            $0.search.volumeSearch.phase = .loaded
            $0.search.volumeSearch.results = volumes
        }

        #expect(Set(asked.value.map(\.path)) == ["", PersonalSpace.rootPath])
        #expect(store.state.searchHit(id: volumeHit.id) == volumeHit)
        #expect(!store.state.isEverySearchLaneEmpty)
    }

    @Test("From a volume, Everywhere stays one request")
    func aVolumeAsksOnce() async {
        let clock = TestClock()
        let asked = LockIsolated<[Asked]>([])
        let store = store(Constants.volumeFolder, clock: clock, asked: asked) { [] }

        await typeQuery(store, splits: false)
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchPhase = .loaded
            $0.search.searchAnsweredTerm = Constants.query
            $0.search.searchAnsweredScope = .everywhere
        }

        #expect(asked.value.map(\.path) == [""])
    }

    @Test("Clearing the term before the wait ends asks neither lane")
    func clearingCancelsBothLanes() async {
        let clock = TestClock()
        let asked = LockIsolated<[Asked]>([])
        let store = store(TestPath.personalDocs, clock: clock, asked: asked) { [] }

        await typeQuery(store, splits: true)
        await store.send(.search(.searchQueryChanged(""))) {
            $0.search.searchQuery = ""
        }
        await store.receiveSearchStart {
            $0.search.searchResults = nil
            $0.search.searchPhase = .idle
            $0.search.searchScope = .thisFolder
            $0.search.volumeSearch = BrowseFeature.VolumeSearch()
        }
        await clock.advance(by: FilesClient.searchDebounce)

        #expect(asked.value.isEmpty)
    }

    struct FailureCase: Sendable, CustomTestStringConvertible {
        let error: FilesClientError
        let phase: DataPhase

        var testDescription: String {
            "\(error)"
        }
    }

    @Test("A volumes failure says so in its section; an account with no volumes just has none", arguments: [
        FailureCase(error: .server(statusCode: 500), phase: .failed(L10n.Browse.searchFailed)),
        FailureCase(error: .forbidden(message: "You do not have access to this volume"), phase: .loaded),
        FailureCase(error: .serverMessage(statusCode: 404, message: "Base path not found."), phase: .loaded),
        FailureCase(error: .offline, phase: .loaded),
    ])
    func volumesFailure(_ testCase: FailureCase) async {
        let clock = TestClock()
        let asked = LockIsolated<[Asked]>([])
        let gate = AsyncGate()
        let error = testCase.error
        let store = store(TestPath.personalDocs, clock: clock, asked: asked, volumesGate: gate) {
            throw error
        }

        await typeQuery(store, splits: true)
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchPhase = .loaded
            $0.search.searchResults = [myHit]
            $0.search.searchAnsweredTerm = Constants.query
            $0.search.searchAnsweredScope = .everywhere
        }
        gate.open()
        await store.receive(\.search.searchVolumesResponse) {
            $0.search.volumeSearch.phase = testCase.phase
        }
    }

    @Test("Show more in Volumes asks the volumes for more and leaves My Files alone")
    func showMoreVolumes() async {
        let clock = TestClock()
        let asked = LockIsolated<[Asked]>([])
        let more = [volumeHit, volumeFolderHit]
        var state = BrowseFixtures.state(TestPath.personalDocs)
        state.search.searchScope = .everywhere
        state.search.searchQuery = Constants.query
        state.search.searchResults = [myHit]
        state.search.searchPhase = .loaded
        state.search.searchAnsweredTerm = Constants.query
        state.search.volumeSearch = BrowseFeature.VolumeSearch(
            phase: .loaded,
            results: [volumeHit],
            shortfall: .firstOnly(count: 1)
        )
        let store = BrowseFixtures.store(state) {
            $0.continuousClock = clock
            $0.filesClient.search = { _, path, _, limit in
                asked.withValue { $0.append(Asked(path: path, limit: limit)) }
                return SearchPage(items: more)
            }
        }

        await store.send(.search(.searchVolumesShowMoreButtonTapped)) {
            $0.search.volumeSearch.limit = FilesClient.searchLimitSteps[1]
            $0.search.volumeSearch.phase = .loading
        }
        await store.receive(\.search.searchVolumesResponse) {
            $0.search.volumeSearch.phase = .loaded
            $0.search.volumeSearch.results = more
            $0.search.volumeSearch.shortfall = nil
        }

        #expect(asked.value == [Asked(path: "", limit: FilesClient.searchLimitSteps[1])])
    }

    @Test("Show more does nothing in either section once the last step was asked")
    func showMoreStopsAtTheLastStep() async throws {
        let last = try #require(FilesClient.searchLimitSteps.last)
        var state = BrowseFixtures.state(TestPath.personalDocs)
        state.search.searchScope = .everywhere
        state.search.searchQuery = Constants.query
        state.search.searchPhase = .loaded
        state.search.searchLimit = last
        state.search.searchShortfall = .firstOnly(count: last)
        state.search.volumeSearch = BrowseFeature.VolumeSearch(
            phase: .loaded,
            limit: last,
            shortfall: .firstOnly(count: last)
        )
        let store = BrowseFixtures.store(state)

        await store.send(.search(.searchShowMoreButtonTapped))
        await store.send(.search(.searchVolumesShowMoreButtonTapped))
    }

    @Test("An answer for an older term never lands in Volumes")
    func staleVolumesAnswerIsIgnored() async {
        var state = BrowseFixtures.state(TestPath.personalDocs)
        state.search.searchScope = .everywhere
        state.search.searchQuery = Constants.query
        state.search.volumeSearch.phase = .loading
        let store = BrowseFixtures.store(state)

        await store.send(.search(.searchVolumesResponse(.success([volumeHit]), term: "pla")))
    }

    @Test("Kind chips filter both sections and count both once the search is done")
    func kindChipsFilterBothSections() {
        var state = BrowseFixtures.state(TestPath.personalDocs)
        state.search.searchScope = .everywhere
        state.search.searchQuery = Constants.query
        state.search.searchResults = [myHit]
        state.search.volumeSearch.results = [volumeHit, volumeFolderHit]

        #expect(Set(state.availableSearchCategories) == [.document, .folder])
        #expect(state.searchCategoryCounts[.document] == 2)

        state.search.volumeSearch.phase = .loading
        #expect(state.searchCategoryCounts.isEmpty)
        state.search.volumeSearch.phase = .loaded

        state.search.selectedSearchCategories = [.folder]

        #expect(state.displayedSearchResults?.isEmpty == true)
        #expect(state.displayedVolumeResults == [volumeFolderHit])
        #expect(!state.isEverySearchLaneEmpty)
    }
}
