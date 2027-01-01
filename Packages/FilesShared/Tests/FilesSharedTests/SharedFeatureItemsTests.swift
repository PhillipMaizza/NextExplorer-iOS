import ComposableArchitecture
import CoreModels
@testable import FilesShared
import FilesShareLinks
import FilesSupport
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SharedFeatureItemsTests {
    let serverURL = TestHost.serverURL
    let day: TimeInterval = 86_400
    let anna = User(id: "u1", username: "anna", email: nil, displayName: TestUser.annaName)
    let jonas = User(id: "u2", username: "jonas", email: nil, displayName: TestUser.jonasName)
    let lea = User(id: "u3", username: "lea", email: nil, displayName: "Lea Sato")

    /// A By me link on `path`, created `age` seconds after the mock date so the default
    /// newest first sort puts higher ages first.
    func byMe(
        _ id: String,
        path: String,
        space: String? = nil,
        users: [String]? = nil,
        expiresAt: Date? = nil,
        downloads: Int = 0,
        openedAt: Date? = nil,
        age: TimeInterval = 0,
        label: String? = nil
    ) -> Share {
        Share(
            id: id,
            shareToken: "tok\(id)",
            ownerId: "me",
            sourcePath: path,
            sourceSpace: space,
            isDirectory: false,
            accessMode: .readonly,
            sharingType: users == nil ? .anyone : .users,
            hasPassword: false,
            expiresAt: expiresAt,
            label: label,
            downloadCount: downloads,
            lastAccessedAt: openedAt,
            permittedUserIds: users,
            createdAt: MockDate.date.addingTimeInterval(age),
            updatedAt: MockDate.date
        )
    }

    func withMe(
        _ id: String,
        owner: String,
        name: String,
        label: String? = nil,
        age: TimeInterval = 0
    ) -> Share {
        Share(
            id: id,
            shareToken: "tok\(id)",
            ownerId: owner,
            sourceName: name,
            isDirectory: false,
            accessMode: .readonly,
            sharingType: .users,
            hasPassword: false,
            label: label,
            createdAt: MockDate.date.addingTimeInterval(age),
            updatedAt: MockDate.date
        )
    }

    func state(byMe: [Share] = [], withMe: [Share] = []) -> SharedFeature.State {
        var state = SharedFeature.State(serverURL: serverURL)
        state.now = MockDate.date
        state.byMe = IdentifiedArray(uniqueElements: byMe)
        state.withMe = IdentifiedArray(uniqueElements: withMe)
        state.userNames = Dictionary(uniqueKeysWithValues: [anna, jonas, lea].map { (
            $0.id,
            $0.displayName ?? $0.username
        ) })
        return state
    }

    // MARK: Grouping

    @Test
    func sharesOfOnePathBecomeOneItemWithFullyExpiredItemsLast() {
        let link = byMe("a", path: "/Work/Roadmap/", age: 30)
        let people = byMe("b", path: "Work/Roadmap", users: ["u1"], age: 20)
        let lapsed = byMe("c", path: "Old/invoice.pdf", expiresAt: MockDate.date, age: 40)
        let solo = byMe("d", path: "Keynote.key", users: ["u2"], age: 10)

        let items = state(byMe: [link, people, lapsed, solo]).items(for: .byMe)

        #expect(items.map(\.name) == [TestFolder.roadmap, "Keynote.key", "invoice.pdf"])
        #expect(items[0].shares.map(\.id) == ["b", "a"])
        #expect(items[0].location == TestFolder.work)
        #expect(items[1].location == nil)
        #expect(items[2].isExpired)
        #expect(items[2].badges.first?.expiry == .expired)
    }

    @Test(arguments: [
        (SortDirection.descending, ["new.md", "mid.md", "old.md"]),
        (SortDirection.ascending, ["old.md", "mid.md", "new.md"]),
    ])
    func sortingByDateSharedFollowsTheNewestShareInTheDirection(direction: SortDirection, names: [String]) {
        var shared = state(byMe: [
            byMe("a", path: "mid.md", age: 20),
            byMe("b", path: "new.md", age: 30),
            byMe("c", path: "old.md", age: 10),
        ])
        shared.sortOption = .dateShared
        shared.sortDirection = direction

        #expect(shared.items(for: .byMe).map(\.name) == names)
    }

    @Test(arguments: [SortDirection.ascending, .descending])
    func sharesCreatedTogetherFallBackToTheirNameAscending(direction: SortDirection) {
        var shared = state(byMe: [byMe("a", path: "b.md"), byMe("b", path: "A.md"), byMe("c", path: "c.md")])
        shared.sortOption = .dateShared
        shared.sortDirection = direction

        #expect(shared.items(for: .byMe).map(\.name) == ["A.md", "b.md", "c.md"])
    }

    @Test
    func theSamePathInAnotherSpaceStaysItsOwnItem() {
        let personal = byMe("a", path: "Notes.md", space: TestPath.personalSpace)
        let volume = byMe("b", path: "Notes.md", space: "volume")

        #expect(state(byMe: [personal, volume]).items(for: .byMe).count == 2)
    }

    @Test
    func withMeKeepsEveryShareApartAndNamesTheSharer() {
        let first = withMe("w1", owner: "u1", name: TestFile.capitalReportPDF, age: 10)
        let second = withMe("w2", owner: "u9", name: TestFile.capitalReportPDF)

        let items = state(withMe: [first, second]).items(for: .withMe)

        #expect(items.map(\.id) == ["w1", "w2"])
        #expect(items[0].badges[0].people == [SharePerson(id: "u1", name: TestUser.annaName)])
        #expect(items[1].badges[0].people[0].name == state().sharedByLabel(for: second))
        #expect(items.allSatisfy { $0.location == nil })
    }

    @Test("A received share is titled by its owner's label, as the web names it, and keeps its file name")
    func withMeTitlesAShareByItsLabel() throws {
        let labelled = withMe("w1", owner: "u1", name: TestFile.capitalReportPDF, label: "Night notes")
        let plain = withMe("w2", owner: "u1", name: TestFile.capitalNotesText)

        let items = state(withMe: [labelled, plain]).items(for: .withMe)
        let titled = try #require(items.first { $0.id == "w1" })
        let untitled = try #require(items.first { $0.id == "w2" })
        #expect(titled.title == "Night notes")
        #expect(titled.name == TestFile.capitalReportPDF)
        #expect(untitled.title == TestFile.capitalNotesText)
    }

    @Test("Searching With me finds a labelled share by its file or folder name too, as the web does")
    func withMeSearchFindsALabelledShareByItsName() {
        var searched = state(withMe: [withMe("w1", owner: "u1", name: "QA Night", label: "Night notes")])
        searched.searchQuery = "QA Night"

        #expect(searched.displayedShares(for: .withMe).map(\.id) == ["w1"])
    }

    @Test
    func unresolvedRecipientsCountAsUnnamed() {
        let share = byMe("a", path: "Plan.md", users: ["u1", "u99"])

        let badge = state(byMe: [share]).items(for: .byMe)[0].badges[0]

        #expect(badge.people.map(\.id) == ["u1"])
        #expect(badge.unnamedCount == 1)
        #expect(!badge.isAnyone)
    }

    // MARK: Filter row

    @Test
    func filterOptionsCountItemsPerPersonMostSharedFirst() {
        let shares = [
            byMe("a", path: TestFolder.roadmap, age: 40),
            byMe("b", path: TestFolder.roadmap, users: ["u2", "u1"], age: 30),
            byMe("c", path: TestFile.budgetSheet, users: ["u2"], age: 20),
            byMe("d", path: "Logo.png", users: ["u3", "u99"], age: 10),
        ]

        let options = state(byMe: shares).filterOptions(for: .byMe)

        #expect(options.map(\.filter) == [.all, .anyone, .people(["u2"]), .people(["u1"]), .people(["u3"])])
        #expect(options.map(\.count) == [3, 1, 2, 1, 1])
    }

    @Test
    func withMeOffersSharersButNoAnyone() {
        let shares = [withMe("w1", owner: "u1", name: "A"), withMe("w2", owner: "u2", name: "B")]

        let options = state(withMe: shares).filterOptions(for: .withMe)

        #expect(options.map(\.filter) == [.all, .people(["u1"]), .people(["u2"])])
    }

    @Test
    func theFilterRowHidesWhenItCouldNarrowNothing() {
        let onePerson = state(byMe: [byMe("a", path: "A", users: ["u1"])])
        let twoPeople = state(byMe: [byMe("a", path: "A", users: ["u1"]), byMe("b", path: "B", users: ["u2"])])
        var filtered = onePerson
        filtered.filters[.byMe] = .people(["u1"])

        #expect(!onePerson.isFilterRowVisible(for: .byMe))
        #expect(twoPeople.isFilterRowVisible(for: .byMe))
        #expect(filtered.isFilterRowVisible(for: .byMe))
    }

    @Test
    func choosingAFilterNarrowsTheListAndAllClearsIt() async {
        let shares = [
            byMe("a", path: TestFolder.roadmap, age: 30),
            byMe("b", path: TestFolder.roadmap, users: ["u1"], age: 20),
            byMe("c", path: TestFile.budgetSheet, users: ["u2"], age: 10),
        ]
        let store = TestStore(initialState: state(byMe: shares)) {
            SharedFeature()
        }

        await store.send(.filterChanged(.byMe, .people(["u2"]))) { $0.filters[.byMe] = .people(["u2"]) }
        #expect(store.state.items(for: .byMe).map(\.name) == [TestFile.budgetSheet])
        #expect(store.state.items(for: .withMe).isEmpty)

        await store.send(.filterChanged(.byMe, .anyone)) { $0.filters[.byMe] = .anyone }
        // The item keeps only its link share under Anyone.
        #expect(store.state.items(for: .byMe).map(\.shares.count) == [1])

        await store.send(.filterChanged(.byMe, .all)) { $0.filters[.byMe] = nil }
        #expect(store.state.items(for: .byMe).count == 2)
    }

    @Test
    func peopleWithASharedItemJoinThePickAndOthersStartANewOne() async {
        let shares = [
            byMe("a", path: TestFolder.roadmap, users: ["u1", "u2"], age: 30),
            byMe("b", path: TestFile.budgetSheet, users: ["u1"], age: 20),
            byMe("c", path: "Notes.md", users: ["u3"], age: 10),
        ]
        let store = TestStore(initialState: state(byMe: shares)) {
            SharedFeature()
        }

        await store.send(.filterChanged(.byMe, .people(["u1"]))) { $0.filters[.byMe] = .people(["u1"]) }
        let dimmed = store.state.filterOptions(for: .byMe).filter(\.isDimmed).compactMap(\.filter.personID)
        #expect(dimmed == ["u3"])

        await store.send(.filterChanged(.byMe, .people(["u2"]))) { $0.filters[.byMe] = .people(["u1", "u2"]) }
        #expect(store.state.items(for: .byMe).map(\.name) == [TestFolder.roadmap])

        await store.send(.filterChanged(.byMe, .people(["u1"]))) { $0.filters[.byMe] = .people(["u2"]) }
        await store.send(.filterChanged(.byMe, .people(["u3"]))) { $0.filters[.byMe] = .people(["u3"]) }
        await store.send(.filterChanged(.byMe, .people(["u3"]))) { $0.filters[.byMe] = nil }
    }

    @Test
    func withMeKeepsWhatAnyPickedSharerShared() async {
        let shares = [
            withMe("w1", owner: "u1", name: "Q3.pdf"),
            withMe("w2", owner: "u2", name: "Plan.md"),
            withMe("w3", owner: "u3", name: "Notes.md"),
        ]
        let store = TestStore(initialState: state(withMe: shares)) {
            SharedFeature()
        }

        await store.send(.filterChanged(.withMe, .people(["u1"]))) { $0.filters[.withMe] = .people(["u1"]) }
        await store.send(.filterChanged(.withMe, .people(["u2"]))) { $0.filters[.withMe] = .people(["u1", "u2"]) }
        #expect(Set(store.state.items(for: .withMe).map(\.name)) == ["Q3.pdf", "Plan.md"])
        #expect(!store.state.filterOptions(for: .withMe).contains { $0.isDimmed })
    }

    @Test
    func deletingThePersonsLastShareResetsTheirFilter() async {
        var initial = state(byMe: [byMe("a", path: "A", users: ["u1"]), byMe("b", path: "B", users: ["u2"])])
        initial.filters[.byMe] = .people(["u1"])
        let store = TestStore(initialState: initial) {
            SharedFeature()
        }

        await store.send(.deleteResponse("a", .success(true))) {
            $0.byMe.remove(id: "a")
            $0.filters[.byMe] = nil
        }
    }

    // MARK: Expiry

    /// One item with two shares: a link opened once, and a people share downloaded more.
    var roadmapShares: [Share] {
        [
            byMe("a", path: TestFolder.roadmap, downloads: 4, openedAt: MockDate.date),
            byMe("b", path: TestFolder.roadmap, users: ["u1", "u2"], downloads: 6, age: 1),
        ]
    }
}
