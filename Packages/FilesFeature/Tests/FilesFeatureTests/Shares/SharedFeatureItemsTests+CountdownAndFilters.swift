import ComposableArchitecture
import CoreModels
@testable import FilesFeature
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
            $0.userNames = ["u2": "Jonas Keller"]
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

    @Test
    func aSearchThatTheFilterEmptiesCountsAsNoResults() {
        var current = state(byMe: [
            byMe("a", path: "Roadmap", users: ["u1"]),
            byMe("b", path: "Budget", users: ["u2"], age: 1),
        ])
        current.searchQuery = "Budget"
        #expect(!current.isSearchWithoutResults(for: .byMe))

        current.filters[.byMe] = .people(["u1"])
        #expect(current.isSearchWithoutResults(for: .byMe))
    }

    @Test
    func theFactsNameTheExpiryAndExplainAnExpiredLink() {
        let share = byMe("a", path: "A", expiresAt: MockDate.date.addingTimeInterval(-day))
        let expired = SharedShareFacts(share: share, notice: .expired, dateFormat: .dashYearMonthDay)
        let soon = SharedShareFacts(share: share, notice: .daysLeft(2), dateFormat: .dashYearMonthDay)
        let undated = SharedShareFacts(share: byMe("b", path: "B"), notice: nil, dateFormat: .dashYearMonthDay)

        #expect(expired.isExpired)
        #expect(expired.expiresTitle == L10n.Shared.metaExpired)
        #expect(expired.expiredNote != nil)
        #expect(soon.expiresTitle == L10n.Shared.metaExpires)
        #expect(soon.expiredNote == nil)
        #expect(undated.expires == L10n.Common.never)
        #expect(undated.lastOpened == L10n.Common.never)
        #expect(undated.password == L10n.Common.off)
        guard case .warning = soon.expiresStyle, case .error = expired.expiresStyle,
              case .secondary = undated.expiresStyle
        else {
            Issue.record("Expiry colours should follow the notice")
            return
        }
    }

    @Test
    func theAudienceTitleCountsPeopleOrNamesThePublicLink() {
        #expect(byMe("a", path: "A").audienceTitle == L10n.Shared.anyoneWithLink)
        #expect(byMe("b", path: "B", users: ["u1", "u2"]).audienceTitle == L10n.Shared.peopleCount(2))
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

    @Test("The Shared table opens By me by name and With me newest first, and a header sorts by its column")
    func sharedTableSortsByItsColumns() {
        typealias Column = SharedTableColumns.Column
        let current = state(
            byMe: [byMe("a", path: "Zeta", downloads: 1), byMe("b", path: "Alpha", downloads: 9, age: 1)],
            withMe: [withMe("c", owner: "u1", name: "Old"), withMe("d", owner: "u2", name: "New", age: 5)]
        )
        let mine = SharedTableModel(state: current, segment: .byMe)
        let received = SharedTableModel(state: current, segment: .withMe)

        #expect(mine.rows(placeholders: [], sortOrder: Column.defaultSortOrder(isByMe: true)).map(\.name) == [
            "Alpha",
            "Zeta",
        ])
        #expect(received.rows(placeholders: [], sortOrder: Column.defaultSortOrder(isByMe: false)).map(\.name) == [
            "New",
            "Old",
        ])
        #expect(mine.rows(placeholders: [], sortOrder: [Column.downloads.comparator(.forward)]).map(\.name) == [
            "Zeta",
            "Alpha",
        ])
        #expect(SharedTableColumns(width: 0, isByMe: true).visible == [.name])
    }
}
