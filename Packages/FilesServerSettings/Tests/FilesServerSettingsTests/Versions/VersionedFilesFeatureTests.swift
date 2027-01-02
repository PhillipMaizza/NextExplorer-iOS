import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct VersionedFilesFeatureTests: VersionedFilesTestSupport {
    let pageGate = AsyncGate()
    let pageCalls = LockIsolated<[VersionedFilesPageCall]>([])
    let detailCalls = LockIsolated<[String]>([])
    let deleteCalls = LockIsolated<[VersionedFilesDeleteCall]>([])

    // MARK: Loading

    @Test
    func loadingShowsTheFirstPage() async {
        let page = VersionedFilesPage(
            files: [VersionedFile(id: "f1", name: "a")],
            total: 1,
            totalBytes: 100,
            totalVersions: 2
        )
        let store = makeStore(page: { _, _ in page })

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(.pageResponse(.success(page))) {
            $0.phase = .loaded
            $0.page = page
        }
        #expect(pageCalls.value == [VersionedFilesPageCall(filter: VersionedFilesFilter(), offset: 0, limit: 25)])
    }

    @Test
    func filtersAreDisabledOnlyWithNoHistoryAndNoFilter() {
        var state = loadedState(total: 0)
        #expect(state.isFilterDisabled)
        state.filter.state = .orphaned
        #expect(!state.isFilterDisabled)
        state = loadedState(files: [file("f1")])
        #expect(!state.isFilterDisabled)
    }

    @Test
    func appearingAgainDoesNotReload() async {
        let store = makeStore(loadedState(files: [file("f1")]))

        await store.send(.onAppear)
        #expect(pageCalls.value.isEmpty)
    }

    @Test
    func aFirstLoadFailureIsTheFailedPhase() async {
        let store = makeStore(page: { _, _ in throw FilesClientError.server(statusCode: 403) })

        await store.send(.onAppear) { $0.phase = .loading }
        await store
            .receive(.pageResponse(.failure(.server(statusCode: 403)))) { $0.phase = .failed(L10n.Error.server(403)) }
    }

    @Test
    func appearingAgainAfterAFailedFirstLoadTriesAgain() async {
        var state = State(serverURL: serverURL)
        state.phase = .failed(TestFailure.offline)
        let page = VersionedFilesPage(files: [VersionedFile(id: "f1", name: "a")], total: 1)
        let store = makeStore(state, page: { _, _ in page })

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(.pageResponse(.success(page))) {
            $0.phase = .loaded
            $0.page = page
        }
    }

    @Test
    func aLaterFailureKeepsThePage() async {
        let store = makeStore(loadedState(files: [file("f1")]), page: { _, _ in throw FilesClientError.offline })

        await store.send(.searchSubmitted) { $0.running.insert(.reloading) }
        await store.receive(.pageResponse(.failure(.offline))) {
            $0.running.remove(.reloading)
            $0.listFailure = .loading(L10n.Error.offline)
        }
        #expect(store.state.files.map(\.id) == ["f1"])
    }

    @Test
    func aPageThatDropsAFileAlsoDropsItsHistoryAndSelection() async {
        var state = loadedState(files: [file("f1"), file("f2")])
        let detail = VersionedFileDetail(versions: [Self.version(TestETag.first)])
        state.details = ["f1": detail, "f2": VersionedFileDetail(versions: [Self.version(TestETag.second)])]
        state.selection = ["f1": [TestETag.first], "f2": [TestETag.second]]
        let page = VersionedFilesPage(files: [file("f1")], total: 1)
        let store = makeStore(state, page: { _, _ in page })

        await store.send(.searchSubmitted) { $0.running.insert(.reloading) }
        await store.receive(.pageResponse(.success(page))) {
            $0.running.remove(.reloading)
            $0.page = page
            $0.details = ["f1": detail]
            $0.selection = ["f1": [TestETag.first]]
        }
    }

    // MARK: Filters

    struct FilterCase: Sendable {
        let action: VersionedFilesFeature.Action
        let expected: VersionedFilesFilter
    }

    @Test(
        "Changing a filter goes back to the first page and closes every row",
        arguments: [
            FilterCase(action: .zoneFilterChanged("z1"), expected: VersionedFilesFilter(zoneID: "z1")),
            FilterCase(action: .stateFilterChanged(.orphaned), expected: VersionedFilesFilter(state: .orphaned)),
            FilterCase(action: .sortChanged(.path), expected: VersionedFilesFilter(sort: .path)),
        ]
    )
    func changingAFilterGoesBackToTheFirstPageAndClosesEveryRow(_ testCase: FilterCase) async {
        var state = loadedState(files: [file("f1")], total: 80, offset: 50)
        state.expanded = ["f1"]
        let page = VersionedFilesPage()
        let store = makeStore(state, page: { _, _ in page })

        await store.send(testCase.action) {
            $0.filter = testCase.expected
            $0.submittedFilter = testCase.expected
            $0.offset = 0
            $0.expanded = []
            $0.running.insert(.reloading)
        }
        await receivePage(store, page)
        #expect(pageCalls.value == [VersionedFilesPageCall(filter: testCase.expected, offset: 0, limit: 25)])
    }

    @Test("Resetting the filters goes back to the first page and keeps the typed search")
    func resettingTheFiltersKeepsTheSearch() async {
        var state = loadedState(files: [file("f1")], total: 80, offset: 50)
        state.expanded = ["f1"]
        state.filter = VersionedFilesFilter(query: TestValue.report, zoneID: "z1", state: .orphaned, sort: .path)
        let page = VersionedFilesPage()
        let store = makeStore(state, page: { _, _ in page })
        let expected = VersionedFilesFilter(query: TestValue.report)

        await store.send(.filtersReset) {
            $0.filter = expected
            $0.submittedFilter = expected
            $0.offset = 0
            $0.expanded = []
            $0.running.insert(.reloading)
        }
        await receivePage(store, page)
        #expect(pageCalls.value == [VersionedFilesPageCall(filter: expected, offset: 0, limit: 25)])
    }

    @Test
    func submittingTheSearchSendsTheQuery() async {
        let page = VersionedFilesPage()
        let store = makeStore(loadedState(), page: { _, _ in page })

        await store.send(.queryChanged(TestValue.report)) { $0.filter.query = TestValue.report }
        await store.send(.searchSubmitted) {
            $0.submittedFilter.query = TestValue.report
            $0.running.insert(.reloading)
        }
        await receivePage(store, page)
        #expect(pageCalls.value == [VersionedFilesPageCall(
            filter: VersionedFilesFilter(query: TestValue.report),
            offset: 0,
            limit: 25
        )])
    }

    // MARK: Paging

    @Test
    func nextAndPreviousMoveByOnePage() async {
        let files = (0 ..< 25).map { file("f\($0)") }
        let store = makeStore(loadedState(files: files, total: 60), page: { _, offset in
            VersionedFilesPage(files: files, total: 60, offset: offset)
        })

        await store.send(.nextPageButtonTapped) {
            $0.running.insert(.reloading)
        }
        await receivePage(store, VersionedFilesPage(files: files, total: 60, offset: 25))
        await store.send(.nextPageButtonTapped) {
            $0.running.insert(.reloading)
        }
        await receivePage(store, VersionedFilesPage(files: files, total: 60, offset: 50))
        await store.send(.previousPageButtonTapped) {
            $0.running.insert(.reloading)
        }
        await receivePage(store, VersionedFilesPage(files: files, total: 60, offset: 25))

        #expect(pageCalls.value.map(\.offset) == [25, 50, 25])
    }

    @Test("Owner names are asked for again only when a page has an owner not seen yet", arguments: [
        ([TestUser.jane], 0),
        ([TestUser.jane, TestUser.bob], 1),
    ])
    func ownerNamesAreReused(owners: [String], requests: Int) async {
        let files = (0 ..< 25).map { file("f\($0)") }
        let zones = owners.map { VersionedZone(id: $0, kind: .personal, name: $0) }
        var state = loadedState(files: files, total: 60)
        state.page?.zones = [named(TestUser.jane, TestUser.janeName)]
        let store = makeStore(state, page: { _, offset in
            VersionedFilesPage(files: files, total: 60, offset: offset, zones: zones)
        })
        let asked = LockIsolated(0)
        store.dependencies.filesClient.listUsers = { _ in
            asked.withValue { $0 += 1 }
            return [
                User(id: TestUser.jane, username: TestUser.jane, email: nil, displayName: TestUser.janeName),
                User(id: TestUser.bob, username: TestUser.bob, email: nil, displayName: TestUser.annaName),
            ]
        }

        await store.send(.nextPageButtonTapped) { $0.running.insert(.reloading) }
        await receivePage(store, VersionedFilesPage(
            files: files, total: 60, offset: 25,
            zones: [named(TestUser.jane, TestUser.janeName), named(TestUser.bob, TestUser.annaName)]
                .filter { owners.contains($0.name) }
        ))

        #expect(asked.value == requests)
    }

    private func named(_ id: String, _ ownerName: String) -> VersionedZone {
        var zone = VersionedZone(id: id, kind: .personal, name: id)
        zone.ownerName = ownerName
        return zone
    }

    @Test
    func nextDoesNothingOnTheLastPageAndPreviousDoesNothingOnTheFirst() async {
        let store = makeStore(loadedState(files: [file("f1")], total: 1))

        await store.send(.nextPageButtonTapped)
        await store.send(.previousPageButtonTapped)
        #expect(pageCalls.value.isEmpty)
    }

    @Test
    func changingPageClosesTheOpenRows() async {
        let files = (0 ..< 25).map { file("f\($0)") }
        var state = loadedState(files: files, total: 60)
        state.expanded = ["f1"]
        let page = VersionedFilesPage(files: files, total: 60, offset: 25)
        let store = makeStore(state, page: { _, _ in page })

        await store.send(.nextPageButtonTapped) {
            $0.expanded = []
            $0.running.insert(.reloading)
        }
        await receivePage(store, page)
    }

    // MARK: Opening a history

    @Test
    func openingARowLoadsItsVersionsOnce() async {
        let detail = VersionedFileDetail(versions: [Self.version(TestETag.first)], totalBytes: 10)
        let store = makeStore(loadedState(files: [file("f1")]), detail: { _ in detail })

        await store.send(.fileToggled("f1")) { $0.expanded = ["f1"] }
        await store.receive(.detailResponse(fileID: "f1", .success(detail))) { $0.details["f1"] = detail }

        await store.send(.fileToggled("f1")) { $0.expanded = [] }
        await store.send(.fileToggled("f1")) { $0.expanded = ["f1"] }
        #expect(detailCalls.value == ["f1"])
    }

    @Test
    func aFailedHistoryReadShowsTheErrorUnderTheRowAndRetriesOnReopen() async {
        let attempts = LockIsolated(0)
        let detail = VersionedFileDetail(versions: [Self.version(TestETag.first)])
        let store = makeStore(loadedState(files: [file("f1")]), detail: { _ in
            if attempts.withValue({ $0 += 1; return $0 }) == 1 {
                throw FilesClientError.offline
            }
            return detail
        })

        await store.send(.fileToggled("f1")) { $0.expanded = ["f1"] }
        await store
            .receive(.detailResponse(fileID: "f1", .failure(.offline))) { $0.detailErrors["f1"] = L10n.Error.offline }
        #expect(store.state.details["f1"] == nil)

        await store.send(.fileToggled("f1")) { $0.expanded = [] }
        await store.send(.fileToggled("f1")) {
            $0.expanded = ["f1"]
            $0.detailErrors["f1"] = nil
        }
        await store.receive(.detailResponse(fileID: "f1", .success(detail))) { $0.details["f1"] = detail }
        #expect(detailCalls.value == ["f1", "f1"])
    }

    @Test("After a failed page, Next asks for the same page again instead of skipping one")
    func aFailedNextPageIsAskedForAgain() async {
        let files = (0 ..< 25).map { file("f\($0)") }
        let store = makeStore(loadedState(files: files, total: 100), page: { _, _ in throw FilesClientError.offline })

        for _ in 0 ..< 2 {
            await store.send(.nextPageButtonTapped) {
                $0.running.insert(.reloading)
                $0.listFailure = nil
            }
            await store.receive(\.pageResponse.failure) {
                $0.running = []
                $0.listFailure = .loading(L10n.Error.offline)
            }
        }
        await store.send(.refreshButtonTapped) {
            $0.running.insert(.reloading)
            $0.listFailure = nil
        }
        await store.receive(\.pageResponse.failure) {
            $0.running = []
            $0.listFailure = .loading(L10n.Error.offline)
        }
        #expect(pageCalls.value.map(\.offset) == [25, 25, 0])
    }

    @Test("A search typed but not submitted is not used by the next page")
    func aTypedSearchWaitsForSubmit() async {
        let files = (0 ..< 25).map { file("f\($0)") }
        let page = VersionedFilesPage(files: files, total: 60, offset: 25)
        let store = makeStore(loadedState(files: files, total: 60), page: { _, _ in page })

        await store.send(.queryChanged(TestSearch.term)) { $0.filter.query = TestSearch.term }
        await store.send(.nextPageButtonTapped) {
            $0.running.insert(.reloading)
        }
        await receivePage(store, page)
        await store.send(.searchSubmitted) {
            $0.submittedFilter.query = TestSearch.term
            $0.offset = 0
            $0.running.insert(.reloading)
        }
        await receivePage(store, page)
        #expect(pageCalls.value.map(\.filter.query) == ["", TestSearch.term])
    }
}
