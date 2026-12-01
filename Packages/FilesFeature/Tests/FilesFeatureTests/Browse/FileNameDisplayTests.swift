@testable import FilesFeature
import Testing
import TestUtils

struct FileNameDisplayTests {
    @Test func hiddenExtensionComesBackOnRename() {
        let shown = displayFileName(TestFile.report, isDirectory: false, showExtension: false)
        let hidden = hiddenFileExtension(TestFile.report, isDirectory: false, showExtension: false)
        #expect(shown == "report")
        #expect(shown + hidden == TestFile.report)
        #expect("summary" + hidden == "summary.pdf")
    }

    @Test func nothingHiddenWhenShownOrNotAFile() {
        #expect(hiddenFileExtension(TestFile.report, isDirectory: false, showExtension: true).isEmpty)
        #expect(hiddenFileExtension("Projects.v2", isDirectory: true, showExtension: false).isEmpty)
        #expect(hiddenFileExtension("README", isDirectory: false, showExtension: false).isEmpty)
    }
}
