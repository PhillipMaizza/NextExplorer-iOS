import FilesSupport
import Localization
import Testing
import TestUtils

@Suite("FileNameValidation")
struct FileNameValidationTests {
    @Test("edge case: a path separator is rejected before any network call", arguments: ["foo/bar", "foo\\bar", "a/b"])
    func separatorsRejected(name: String) {
        #expect(FileNameValidation.errorMessage(forTrimmed: name) == L10n.Browse.nameErrorSeparators)
        #expect(!FileNameValidation.isAcceptable(trimmed: name))
    }

    @Test(
        "edge case: the names the server reserves are rejected: ., .., the trash zone and a NUL",
        arguments: [".", "..", ".nextexplorer", "a\u{0}b"]
    )
    func reservedRejected(name: String) {
        #expect(FileNameValidation.errorMessage(forTrimmed: name) == L10n.Browse.nameErrorReserved)
        #expect(!FileNameValidation.isAcceptable(trimmed: name))
    }

    @Test("empty is not an error message (the disabled button expresses that), but is not acceptable")
    func emptyHasNoMessageButIsNotAcceptable() {
        #expect(FileNameValidation.errorMessage(forTrimmed: "") == nil)
        #expect(!FileNameValidation.isAcceptable(trimmed: ""))
    }

    @Test(
        "ordinary names, including dotfiles and names with spaces or dots, pass",
        arguments: [TestFolder.reports, "vacation photos", "archive.2026", ".gitignore", "..leading", "a.b.c", "日本語"]
    )
    func ordinaryNamesPass(name: String) {
        #expect(FileNameValidation.isAcceptable(trimmed: name))
    }
}
