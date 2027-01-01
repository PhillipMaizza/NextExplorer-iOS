import CoreModels
@testable import FilesTrash
import Localization
import Testing
import TestUtils

@Suite("Trash notice title and reason")
struct TrashNoticeTests {
    @Test("The first line is the title, the rest the reason, and a later notice counts on")
    func firstLineIsTheTitle() {
        let first = TrashNotice.after(nil, lines: ["Restored 1 item", "Renamed", "Shares kept"], kind: .success)
        #expect(first.title == "Restored 1 item")
        #expect(first.reason == "Renamed\nShares kept")

        let next = TrashNotice.after(first, lines: ["Emptied"], kind: .success)
        #expect(next.title == "Emptied")
        #expect(next.reason == nil)
        #expect(next.sequence == 2)
    }

    @Test("A failed item is named in the title and the cause as the reason")
    func failureSplitsCountAndCause() {
        let result = TrashActionResult(items: [.init(key: "a", status: .blocked, name: TestFile.aText)])
        let lines = TrashRestoreFeature.summary(of: result)
        #expect(lines == [L10n.Trash.notRestoredNamed(TestFile.aText), TrashActionResult.Status.blocked.reason])
    }
}
