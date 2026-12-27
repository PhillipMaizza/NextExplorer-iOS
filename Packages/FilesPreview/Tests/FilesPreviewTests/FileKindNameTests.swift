@testable import FilesPreview
import Localization
import Testing

@Suite("File kind names")
struct FileKindNameTests {
    @Test("Known kinds read as words, the rest as their extension", arguments: [
        ("DOCX", L10n.FileInfo.kindDocument),
        ("ods", L10n.FileInfo.kindSpreadsheet),
        ("ppt", L10n.FileInfo.kindPresentation),
        ("txt", L10n.FileInfo.kindText),
        ("md", "Markdown"),
        ("jpg", "JPG"),
    ])
    func title(kind: String, expected: String) {
        #expect(FileKindName.title(kind) == expected)
    }
}
