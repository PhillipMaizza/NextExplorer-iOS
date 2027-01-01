import CoreModels
import DesignSystem
import FilesSupport
@testable import FilesTrash
import Foundation
import Localization
import Testing
import TestUtils

@Suite("Trash row text")
@MainActor
struct TrashRowTextTests {
    private enum Constants {
        static let day: TimeInterval = 86400
    }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }

    @Test("A file someone else deleted from my folder through a share is still in My Files")
    func ownFolderDeletedBySomeoneElse() {
        let item = TrashItem(
            id: "shared",
            name: SampleName.notesText,
            deletedBy: .init(label: TestUser.adaName, isYou: false),
            location: .init(isPersonal: true, name: "me", parent: "Shared Folder"),
            openPath: "\(PersonalSpace.rootPath)/Shared Folder"
        )

        #expect(TrashRowText.location(item) == PathTrail.text("\(L10n.Browse.myFiles)/Shared Folder"))
    }

    private func item(
        daysLeft: Double,
        deletedBy: TrashItem.DeletedBy = .init(label: nil, isYou: true),
        isAvailable: Bool = true,
        shareCount: Int = 0
    ) -> TrashItem {
        TrashItem(
            id: "item",
            name: SampleName.notesText,
            expiresAt: MockDate.date.addingTimeInterval(daysLeft * Constants.day),
            deletedBy: deletedBy,
            location: .init(isPersonal: false, name: TestFolder.docs, parent: ""),
            isAvailable: isAvailable,
            shareCount: shareCount
        )
    }

    private func subtitle(_ item: TrashItem) -> String {
        TrashRowText.subtitle(item, now: MockDate.date, calendar: calendar)
    }

    @Test("A row says where the item was and how long it has left")
    func daysLeft() {
        let item = item(daysLeft: 2)
        let left = L10n.Trash.timeLeft(TrashRowText.timeLeft(item, now: MockDate.date, calendar: calendar) ?? "")
        #expect(subtitle(item) == "\(TestFolder.docs)\n\(left.replacingOccurrences(of: " ", with: "\u{00A0}"))")
        #expect(TrashRowText.warning(item, now: MockDate.date, calendar: calendar) == nil)
    }

    @Test("On the last day the warning takes the place of the days")
    func lastDay() {
        let item = item(daysLeft: 0)
        #expect(subtitle(item) == TestFolder.docs)
        #expect(TrashRowText.warning(item, now: MockDate.date, calendar: calendar) == L10n.Trash.lastDay)
    }

    @Test("An item on a volume that is gone says so instead of its days, also on its last day", arguments: [0, 2])
    func unavailable(daysLeft: Double) {
        let item = item(daysLeft: daysLeft, isAvailable: false)
        #expect(subtitle(item) == [TestFolder.docs, L10n.Trash.unavailable]
            .joined(separator: InspectorMetrics.separator))
        #expect(TrashRowText.warning(item, now: MockDate.date, calendar: calendar) == nil)
    }

    @Test("Only somebody else's delete is marked", arguments: [
        (TrashItem.DeletedBy(label: TestUser.adaName, isYou: true), FileRowMark?.none),
        (TrashItem.DeletedBy(label: TestUser.adaName, isYou: false), .person(TestUser.adaName)),
        (TrashItem.DeletedBy(label: TrashItem.DeletedBy.shareLinkLabel, isYou: false), .shareLink),
        (TrashItem.DeletedBy(label: "", isYou: false), nil),
        (TrashItem.DeletedBy(label: nil, isYou: false), nil),
    ])
    func marks(deletedBy: TrashItem.DeletedBy, mark: FileRowMark?) {
        #expect(TrashRowText.mark(item(daysLeft: 2, deletedBy: deletedBy)) == mark)
    }

    @Test("The menu names who deleted it and that it had share links, and is silent about your own plain delete")
    func history() {
        #expect(TrashRowText.history(item(daysLeft: 2)) == nil)
        #expect(TrashRowText.history(item(daysLeft: 2, shareCount: 1)) == L10n.Trash.sharesBadge)
        #expect(TrashRowText.history(item(
            daysLeft: 2,
            deletedBy: .init(label: TestUser.adaName, isYou: false),
            shareCount: 2
        )) ==
            [L10n.Trash.deletedBy(TestUser.adaName), L10n.Trash.sharesBadge]
            .joined(separator: InspectorMetrics.separator))
    }
}
