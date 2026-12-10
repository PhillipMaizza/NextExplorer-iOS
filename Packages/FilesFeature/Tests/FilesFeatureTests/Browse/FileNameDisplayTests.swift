import CoreModels
@testable import FilesFeature
import Testing
import TestUtils

struct FileNameDisplayTests {
    @Test func hiddenExtensionComesBackOnRename() {
        let shown = displayFileName(SampleName.reportPDF, isDirectory: false, showExtension: false)
        let hidden = hiddenFileExtension(SampleName.reportPDF, isDirectory: false, showExtension: false)
        #expect(shown == TestValue.report)
        #expect(shown + hidden == SampleName.reportPDF)
        #expect("summary" + hidden == "summary.pdf")
    }

    @Test func nothingHiddenWhenShownOrNotAFile() {
        #expect(hiddenFileExtension(SampleName.reportPDF, isDirectory: false, showExtension: true).isEmpty)
        #expect(hiddenFileExtension("Projects.v2", isDirectory: true, showExtension: false).isEmpty)
        #expect(hiddenFileExtension("README", isDirectory: false, showExtension: false).isEmpty)
    }
}
