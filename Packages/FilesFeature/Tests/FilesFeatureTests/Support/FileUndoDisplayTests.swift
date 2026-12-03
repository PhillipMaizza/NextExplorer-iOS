import CoreModels
@testable import FilesFeature
import Localization
import Testing
import TestUtils

struct FileUndoDisplayTests {
    private static let item = FileItem(
        name: TestFile.aText,
        path: TestFolder.docs,
        dateModified: MockDate.date,
        size: 1,
        kind: TestKind.text
    )

    @Test(arguments: [
        (FileUndoEntry.Kind.moved([]), L10n.Browse.actionMove),
        (.renamed(item, previousName: TestFile.bText), L10n.Browse.actionRename),
        (.trashed([]), L10n.Trash.moveToTrash),
        (.created([item]), ""),
        (.madeNew(item), ""),
    ])
    func undoMenuNamesTheAction(kind: FileUndoEntry.Kind, actionName: String) {
        #expect(kind.actionName == actionName)
    }
}
