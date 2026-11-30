@testable import FilesFeature
import Testing

struct FileNameDisplayTests {
    @Test func hiddenExtensionComesBackOnRename() {
        let shown = displayFileName("report.pdf", isDirectory: false, showExtension: false)
        let hidden = hiddenFileExtension("report.pdf", isDirectory: false, showExtension: false)
        #expect(shown == "report")
        #expect(shown + hidden == "report.pdf")
        #expect("summary" + hidden == "summary.pdf")
    }

    @Test func nothingHiddenWhenShownOrNotAFile() {
        #expect(hiddenFileExtension("report.pdf", isDirectory: false, showExtension: true).isEmpty)
        #expect(hiddenFileExtension("Projects.v2", isDirectory: true, showExtension: false).isEmpty)
        #expect(hiddenFileExtension("README", isDirectory: false, showExtension: false).isEmpty)
    }
}
