@testable import FilesFeature
import Localization
import Testing
import TestUtils

@Suite("FileNameValidation")
struct FileNameValidationTests {
    @Test("edge case: a path separator is rejected before any network call")
    func separatorsRejected() {
        #expect(FileNameValidation.errorMessage(forTrimmed: "foo/bar") == L10n.Browse.nameErrorSeparators)
        #expect(FileNameValidation.errorMessage(forTrimmed: "foo\\bar") == L10n.Browse.nameErrorSeparators)
        #expect(!FileNameValidation.isAcceptable(trimmed: "a/b"))
    }

    @Test("edge case: the names the server reserves are rejected: ., .., the trash zone and a NUL")
    func reservedRejected() {
        for name in [".", "..", ".nextexplorer", "a\u{0}b"] {
            #expect(FileNameValidation.errorMessage(forTrimmed: name) == L10n.Browse.nameErrorReserved, "\(name)")
            #expect(!FileNameValidation.isAcceptable(trimmed: name))
        }
    }

    @Test("empty is not an error message (the disabled button expresses that), but is not acceptable")
    func emptyHasNoMessageButIsNotAcceptable() {
        #expect(FileNameValidation.errorMessage(forTrimmed: "") == nil)
        #expect(!FileNameValidation.isAcceptable(trimmed: ""))
    }

    @Test("ordinary names, including dotfiles and names with spaces or dots, pass")
    func ordinaryNamesPass() {
        for name in [TestFolder.reports, "vacation photos", "archive.2026", ".gitignore", "..leading", "a.b.c"] {
            #expect(FileNameValidation.isAcceptable(trimmed: name), "\(name) should be acceptable")
        }
    }
}
