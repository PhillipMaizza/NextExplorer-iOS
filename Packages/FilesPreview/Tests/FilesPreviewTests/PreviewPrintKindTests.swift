@testable import FilesPreview
import Testing
import TestUtils

struct PreviewPrintKindTests {
    @Test(arguments: [
        (TestFile.aPDF, PreviewPrintKind?.some(.pdf)),
        (TestFile.aPhoto, .image),
        (TestFile.aText, .text),
        ("a.swift", .text),
        ("a.mp4", nil),
        ("a", nil),
    ])
    func kind(fileName: String, expected: PreviewPrintKind?) {
        #expect(PreviewPrintKind(fileName: fileName) == expected)
    }
}
