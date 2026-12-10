import CoreModels
import DesignSystem
@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

@Suite("Trash row text")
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
            deletedBy: .init(label: "Ada", isYou: false),
            location: .init(isPersonal: true, name: "me", parent: "Shared Folder"),
            openPath: "\(PersonalSpace.rootPath)/Shared Folder"
        )

        #expect(TrashRowText.location(item) == "\(L10n.Browse.myFiles)/Shared Folder")
    }
}
