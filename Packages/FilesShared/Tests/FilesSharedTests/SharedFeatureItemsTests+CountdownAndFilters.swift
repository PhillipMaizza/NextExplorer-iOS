import ComposableArchitecture
import CoreModels
@testable import FilesShared
import FilesShareLinks
import FilesSupport
import Foundation
import Localization
import Testing
import TestUtils

extension SharedFeatureItemsTests {
    @Test
    func aPersonLeavingTheUserListResetsTheirFilter() async {
        var initial = state(byMe: [byMe("a", path: "A", users: ["u1"]), byMe("b", path: "B", users: ["u2"])])
        initial.filters[.byMe] = .people(["u1"])
        let store = TestStore(initialState: initial) {
            SharedFeature()
        }

        await store.send(.usersResponse([jonas])) {
            $0.userNames = ["u2": TestUser.jonasName]
            $0.filters[.byMe] = nil
        }
    }

    @Test
    func theCountdownRoundsUpAndOnlyShowsInTheLastWeek() {
        let current = state()
        let notice = { (offset: TimeInterval) in
            current.expiryNotice(for: byMe("a", path: "A", expiresAt: MockDate.date.addingTimeInterval(offset)))
        }

        #expect(notice(0) == .expired)
        #expect(notice(-day) == .expired)
        #expect(notice(day / 2) == .daysLeft(1))
        #expect(notice(day * 2.5) == .daysLeft(3))
        #expect(notice(day * 7) == .daysLeft(7))
        #expect(notice(day * 7 + 1) == nil)
        #expect(current.expiryNotice(for: byMe("a", path: "A")) == nil)
    }

    @Test
    func theTickAdvancesOnlyWhenACountdownDayTurnsOver() async {
        let expiresAt = MockDate.date.addingTimeInterval(day * 2.5)
        let store = TestStore(initialState: state(byMe: [byMe("a", path: "A", expiresAt: expiresAt)])) {
            SharedFeature()
        }

        await store.send(.expiryTick(MockDate.date.addingTimeInterval(day / 4)))
        let nextDay = MockDate.date.addingTimeInterval(day / 2 + 1)
        await store.send(.expiryTick(nextDay)) { $0.now = nextDay }
        #expect(store.state.expiryNotice(for: store.state.byMe[0]) == .daysLeft(2))
        let lapsed = expiresAt.addingTimeInterval(1)
        await store.send(.expiryTick(lapsed)) { $0.now = lapsed }
        #expect(store.state.items(for: .byMe)[0].isExpired)
    }

    @Test
    func theNearestExpiryIsTheSoonestLiveShareOrTheLastToEnd() {
        let current = state()
        let item = { (shares: [Share], isExpired: Bool) in
            SharedFeature.Item(id: "A", name: "A", location: nil, shares: shares, badges: [], isExpired: isExpired)
        }
        let soon = byMe("soon", path: "A", expiresAt: MockDate.date.addingTimeInterval(day))
        let later = byMe("later", path: "A", expiresAt: MockDate.date.addingTimeInterval(day * 9))
        let never = byMe("never", path: "A")
        let lapsed = byMe("lapsed", path: "A", expiresAt: MockDate.date.addingTimeInterval(-day))
        let older = byMe("older", path: "A", expiresAt: MockDate.date.addingTimeInterval(-day * 3))

        #expect(current.nearestExpiringShare(in: item([later, soon, never, lapsed], false))?.id == "soon")
        #expect(current.nearestExpiringShare(in: item([never, lapsed], false)) == nil)
        #expect(current.nearestExpiringShare(in: item([older, lapsed], true))?.id == "lapsed")
    }

    @Test
    func anItemSumsDownloadsAndKeepsTheLatestOpen() {
        let current = state(byMe: [
            byMe("a", path: "A", downloads: 3, openedAt: MockDate.date.addingTimeInterval(-day)),
            byMe("b", path: "A", downloads: 24, openedAt: MockDate.date.addingTimeInterval(-60), age: 1),
            byMe("c", path: "A", age: 2),
        ])
        let item = current.items(for: .byMe)[0]

        #expect(item.downloadCount == 27)
        #expect(item.lastOpenedAt == MockDate.date.addingTimeInterval(-60))
        #expect(state(byMe: [byMe("d", path: "D")]).items(for: .byMe)[0].lastOpenedAt == nil)
    }

    @Test("The people row has placeholders only while By me loads with nothing to show")
    func peoplePlaceholdersOnlyDuringTheFirstLoadOfByMe() {
        var current = state(byMe: [])
        #expect(!current.isLoadingFirstPeople(for: .byMe))

        current.phases = [.byMe: .loading, .withMe: .loading]
        #expect(current.isLoadingFirstPeople(for: .byMe))
        #expect(!current.isLoadingFirstPeople(for: .withMe))

        current.byMe = [byMe("a", path: TestFolder.roadmap, users: ["u1"])]
        #expect(!current.isLoadingFirstPeople(for: .byMe))
    }

    @Test
    func aSearchThatTheFilterEmptiesCountsAsNoResults() {
        var current = state(byMe: [
            byMe("a", path: TestFolder.roadmap, users: ["u1"]),
            byMe("b", path: "Budget", users: ["u2"], age: 1),
        ])
        current.searchQuery = "Budget"
        #expect(!current.isSearchWithoutResults(for: .byMe))

        current.filters[.byMe] = .people(["u1"])
        #expect(current.isSearchWithoutResults(for: .byMe))
    }

    @Test
    func aMacRowActsOnOneShareOnlyAndListsSeveralAsChildren() {
        let current = state(byMe: roadmapShares + [byMe("c", path: "Budget", age: 2)])
        let items = current.items(for: .byMe)
        let budget = SharedTableRow(item: items[0], expiringShare: nil)
        let roadmap = SharedTableRow(item: items[1], expiringShare: nil)

        #expect(budget.share?.id == "c")
        #expect(budget.children == nil)
        #expect(roadmap.share == nil)
        #expect(roadmap.children?.map(\.id) == [
            .share("a", item: ":Roadmap"),
            .share("b", item: ":Roadmap"),
        ])
        #expect(roadmap.children?.map { $0.share?.id } == ["a", "b"])
        #expect(roadmap.children?.first?.children == nil)
        #expect(SharedTableRow.ID.share("a", item: ":Roadmap").itemID == ":Roadmap")
    }

    @Test
    func macRowsSortByTheirOwnSharesOrTheWholeItem() {
        let current = state(byMe: roadmapShares)
        let roadmap = SharedTableRow(item: current.items(for: .byMe)[0], expiringShare: nil)
        let second = roadmap.children?[1]

        #expect(roadmap.downloadCount == 10)
        #expect(roadmap.recipientCount == 2)
        #expect(roadmap.lastOpenedSortDate == MockDate.date)
        #expect(roadmap.expirySortDate == .distantFuture)
        #expect(second?.downloadCount == 6)
        #expect(second?.lastOpenedAt == nil)
        #expect(second?.lastOpenedSortDate == .distantPast)
        let byDownloads = roadmap.children?.sorted(using: KeyPathComparator(\.downloadCount, order: .reverse))
        #expect(byDownloads?.map { $0.share?.id } == ["b", "a"])
    }

    @Test("Expired links get their own section, each section keeping the table's order")
    func expiredLinksAreTheirOwnSection() {
        let past = Date.distantPast
        let model = SharedTableModel(state: state(byMe: [
            byMe("a", path: TestFolder.zeta),
            byMe("b", path: TestFolder.reports, expiresAt: past),
            byMe("c", path: TestFolder.alpha),
            byMe("d", path: TestFolder.docs, expiresAt: past),
        ]), segment: .byMe)
        let rows = model.rows(
            placeholders: [],
            sortOrder: SharedTableColumns.Column.defaultSortOrder(isByMe: true)
        )

        let sections = model.sections(of: rows)

        #expect(sections.active.map(\.name) == [TestFolder.alpha, TestFolder.zeta])
        #expect(sections.expired.map(\.name) == [TestFolder.docs, TestFolder.reports])
    }

    @Test("The Shared table opens By me by name and With me newest first, and a header sorts by its column")
    func sharedTableSortsByItsColumns() {
        typealias Column = SharedTableColumns.Column
        let current = state(
            byMe: [
                byMe("a", path: TestFolder.zeta, downloads: 1),
                byMe("b", path: TestFolder.alpha, downloads: 9, age: 1),
            ],
            withMe: [withMe("c", owner: "u1", name: "Old"), withMe("d", owner: "u2", name: "New", age: 5)]
        )
        let mine = SharedTableModel(state: current, segment: .byMe)
        let received = SharedTableModel(state: current, segment: .withMe)

        #expect(mine.rows(placeholders: [], sortOrder: Column.defaultSortOrder(isByMe: true)).map(\.name) == [
            TestFolder.alpha,
            TestFolder.zeta,
        ])
        #expect(received.rows(placeholders: [], sortOrder: Column.defaultSortOrder(isByMe: false)).map(\.name) == [
            "New",
            "Old",
        ])
        #expect(mine.rows(placeholders: [], sortOrder: [Column.downloads.comparator(.forward)]).map(\.name) == [
            TestFolder.zeta,
            TestFolder.alpha,
        ])
        #expect(SharedTableColumns(width: 0, isByMe: true).visible == [.name])
    }

    @Test
    func theListSplitsLiveLinksFromExpiredOnesInOrder() {
        let live = byMe("live", path: "Live", expiresAt: MockDate.date.addingTimeInterval(day), age: 1)
        let lapsed = byMe("lapsed", path: "Lapsed", expiresAt: MockDate.date.addingTimeInterval(-1), age: 2)
        let forever = byMe("forever", path: "Forever", age: 0)

        let sections = state(byMe: [live, lapsed, forever]).itemSections(for: .byMe)

        #expect(sections.active.flatMap(\.shares).map(\.id) == ["live", "forever"])
        #expect(sections.expired.flatMap(\.shares).map(\.id) == ["lapsed"])
    }
}

extension SharedFeatureItemsTests {
    @Test("Sorting by expiration puts the soonest first and the links that never expire last, and descending flips it")
    func theExpirationSortKeepsNeverExpiringLast() {
        let soon = byMe("soon", path: "A", expiresAt: MockDate.date.addingTimeInterval(day))
        let later = byMe("later", path: "B", expiresAt: MockDate.date.addingTimeInterval(3 * day))
        let never = byMe("never", path: "C")
        var current = state(byMe: [never, later, soon])
        current.sortOption = .expiration
        current.sortDirection = .ascending

        #expect(current.displayedShares(for: .byMe).map(\.id) == ["soon", "later", "never"])

        current.sortDirection = .descending
        #expect(current.displayedShares(for: .byMe).map(\.id) == ["never", "later", "soon"])
    }
}

extension SharedFeatureItemsTests {
    @Test("Sorting by name orders rows by the name they show, not by the link's label")
    func theNameSortUsesTheShownName() {
        let first = byMe("1", path: "Docs/Meeting.md", label: "Zulu")
        let second = byMe("2", path: "Docs/Vacation", label: "Alpha")
        let third = byMe("3", path: "Docs/Rent")
        var current = state(byMe: [first, second, third])
        current.sortOption = .name
        current.sortDirection = .ascending

        #expect(current.items(for: .byMe).map(\.name) == ["Meeting.md", "Rent", "Vacation"])

        current.sortDirection = .descending
        #expect(current.items(for: .byMe).map(\.name) == ["Vacation", "Rent", "Meeting.md"])
    }
}

extension SharedFeatureItemsTests {
    @Test("An item with several links sorts by its nearest expiry in both directions")
    func theExpirationSortRanksItemsNotLinks() {
        let nearB = byMe("b1", path: "B", expiresAt: MockDate.date.addingTimeInterval(day))
        let middleA = byMe("a1", path: "A", expiresAt: MockDate.date.addingTimeInterval(2 * day))
        let farB = byMe("b2", path: "B", expiresAt: MockDate.date.addingTimeInterval(5 * day))
        var current = state(byMe: [farB, middleA, nearB])
        current.sortOption = .expiration
        current.sortDirection = .ascending

        #expect(current.items(for: .byMe).map(\.name) == ["B", "A"])

        current.sortDirection = .descending
        #expect(current.items(for: .byMe).map(\.name) == ["A", "B"])
    }
}

extension SharedFeatureItemsTests {
    @Test("Typing a search is kept as typed, and cancelling the delete confirmation drops the link it was for")
    func searchAndDeleteCancelAreKept() async {
        let doomed = byMe("a", path: "A")
        var initial = state(byMe: [doomed])
        initial.deleteConfirmationShare = doomed
        let store = TestStore(initialState: initial) { SharedFeature() }

        await store.send(.searchQueryChanged("rep")) { $0.searchQuery = "rep" }
        await store.send(.deleteCancelled) { $0.deleteConfirmationShare = nil }
        #expect(store.state.byMe.count == 1)
    }
}
