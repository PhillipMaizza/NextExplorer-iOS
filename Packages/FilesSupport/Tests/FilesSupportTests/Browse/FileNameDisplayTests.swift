import CoreModels
import FilesSupport
import Testing
import TestUtils

struct FileNameDisplayTests {
    @Test func hiddenExtensionComesBackOnRename() {
        let shown = displayFileName(SampleName.reportPDF, isDirectory: false, showExtension: false)
        let hidden = hiddenFileExtension(SampleName.reportPDF, isDirectory: false, showExtension: false)
        #expect(shown == TestValue.report)
        #expect(shown + hidden == SampleName.reportPDF)
        #expect("summary" + hidden == TestFile.summaryPDF)
    }

    @Test func nothingHiddenWhenShownOrNotAFile() {
        #expect(hiddenFileExtension(SampleName.reportPDF, isDirectory: false, showExtension: true).isEmpty)
        #expect(hiddenFileExtension("Projects.v2", isDirectory: true, showExtension: false).isEmpty)
        #expect(hiddenFileExtension("README", isDirectory: false, showExtension: false).isEmpty)
    }

    struct RenameCase: Sendable {
        let typed: String
        let hidden: String
        let saved: String
    }

    @Test("A hidden extension is put back once, whether or not it was typed", arguments: [
        RenameCase(typed: "fileFoo", hidden: ".pdf", saved: "fileFoo.pdf"),
        RenameCase(typed: "fileFoo.pdf", hidden: ".pdf", saved: "fileFoo.pdf"),
        RenameCase(typed: "fileFoo.PDF", hidden: ".pdf", saved: "fileFoo.PDF"),
        RenameCase(typed: "fileFoo.txt", hidden: ".pdf", saved: "fileFoo.txt.pdf"),
        RenameCase(typed: "archive.tar", hidden: ".gz", saved: "archive.tar.gz"),
        RenameCase(typed: "notes", hidden: "", saved: "notes"),
        RenameCase(typed: "", hidden: ".pdf", saved: ".pdf"),
    ])
    func renamedName(_ rename: RenameCase) {
        #expect(renamedFileName(typed: rename.typed, hiddenExtension: rename.hidden) == rename.saved)
    }

    @Test("Only the last extension is hidden, and a dotfile has none", arguments: [
        (SampleName.reportPDF, ".pdf"),
        ("archive.tar.gz", ".gz"),
        (".env", ""),
    ])
    func hiddenExtensionOfAName(_ name: String, _ expected: String) {
        #expect(hiddenFileExtension(name, isDirectory: false, showExtension: false) == expected)
    }

    @Test("The rename field shows the name without its extension and saves it back with the extension", arguments: [
        (SampleName.reportPDF, false, false, TestValue.report, TestFile.summaryPDF),
        (SampleName.reportPDF, false, true, SampleName.reportPDF, "summary"),
        ("Projects.v2", true, false, "Projects.v2", "summary"),
        (".env", false, false, ".env", "summary"),
    ])
    func renameNaming(
        _ name: String,
        _ isDirectory: Bool,
        _ showsExtension: Bool,
        _ shown: String,
        _ saved: String
    ) {
        let naming = RenameNaming(name: name, isDirectory: isDirectory, showsExtension: showsExtension)
        #expect(naming.initialName == shown)
        #expect(naming.saved("summary") == saved)
    }
}
