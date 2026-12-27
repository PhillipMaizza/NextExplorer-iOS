@testable import FilesSupport
import Foundation
import Testing
import TestUtils

struct TextSnippetTests {
    private func snippet(_ text: String) -> String? {
        TextSnippet.make(from: Data(text.utf8))
    }

    @Test(
        "Text shows as it is, with line endings unified, tabs narrowed, blank edges dropped and unicode kept",
        arguments: [
            ("import SwiftUI\n\nstruct A {}\n", "import SwiftUI\n\nstruct A {}"),
            ("one\r\ntwo\rthree", "one\ntwo\nthree"),
            ("a\n\tb", "a\n  b"),
            ("\n\n  \nfirst\nlast\n\n\n", "first\nlast"),
            ("héllo 日本語 🎉", "héllo 日本語 🎉"),
        ]
    )
    func showsTheTextTidied(text: String, shown: String) {
        #expect(snippet(text) == shown)
    }

    @Test("Only the first twelve lines are kept")
    func keepsTwelveLines() {
        let lines = (1 ... 30).map { "line \($0)" }
        #expect(snippet(lines.joined(separator: "\n"))?.split(separator: "\n").count == 12)
    }

    @Test("A long line is cut at forty characters")
    func cutsLongLines() {
        #expect(snippet(String(repeating: "x", count: 100))?.count == 40)
    }

    @Test("Bytes with a NUL are not text")
    func rejectsNul() {
        #expect(TextSnippet.make(from: Data([0x68, 0x69, 0x00, 0x21])) == nil)
    }

    @Test("Bytes that mostly do not decode are not text")
    func rejectsMostlyUndecodable() {
        #expect(TextSnippet.make(from: Data(repeating: 0xFF, count: 64)) == nil)
    }

    @Test("A file of only blank space has nothing to show", arguments: [" \n\t\n  ", ""])
    func rejectsBlank(text: String) {
        #expect(snippet(text) == nil)
    }

    @Test("A sample cut inside a multibyte character drops the broken character")
    func dropsATornCharacter() {
        let text = String(repeating: "a", count: 4095) + "é"
        #expect(snippet(text)?.contains("\u{FFFD}") == false)
    }

    @Test("Text and code kinds draw their own thumbnail, other files do not", arguments: [
        (TestKind.text, true), (TestKind.swift, true), (TestKind.markdown, true), (TestKind.json, true),
        (TestKind.photo, false), (TestKind.video, false), (TestKind.archive, false), (TestKind.pdf, false),
        (TestKind.mp3, false), (TestKind.pages, false), (TestKind.numbers, false), (TestKind.epub, false),
        (TestKind.usdz, false), (TestKind.googleDocument, false),
    ])
    func recognisesTextKinds(kind: String, isText: Bool) {
        #expect(TextSnippet.isTextKind(kind) == isText)
    }

    @Test("Audio and text files read their own content for a thumbnail", arguments: [
        (TestKind.mp3, true), (TestKind.swift, true), (TestKind.photo, false), (TestKind.video, false),
    ])
    func shouldReadOwnContent(kind: String, readsOwn: Bool) {
        #expect(ThumbnailImage.shouldReadOwnContent(kind: kind) == readsOwn)
    }
}
