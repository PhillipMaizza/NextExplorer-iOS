#if os(macOS)
    @testable import FilesTextViewer
    import Foundation
    import Testing
    import TestUtils

    struct PrettyTextTests {
        private func text(_ fixture: FilesTextViewerFixture) throws -> String {
            try fixture.string().trimmingCharacters(in: .newlines)
        }

        @Test(
            "Compact JSON is indented in its own key order, strings and escaped quotes untouched, whatever the kind's case",
            arguments: [
                (
                    FilesTextViewerFixture.prettyCompact,
                    FilesTextViewerFixture.prettyCompactLaidOut,
                    TestKind.json.uppercased()
                ),
                (.prettyEscaped, .prettyEscapedLaidOut, TestKind.json),
                (.prettyAccent, .prettyAccentLaidOut, TestKind.json),
            ]
        )
        func compactJSONIsIndented(
            compact: FilesTextViewerFixture,
            laidOut: FilesTextViewerFixture,
            kind: String
        ) throws {
            #expect(try PrettyText.format(text(compact), kind: kind) == text(laidOut))
        }

        @Test("JSON crammed onto a few lines is laid out again")
        func crampedJSONIsLaidOutAgain() throws {
            let pretty = try #require(PrettyText.format(text(.prettyCramped), kind: TestKind.json))

            #expect(pretty.contains("\n  \"limits\": {\n    \"mb\": 512,"))
        }

        @Test("Already indented, invalid or other kinds are left as they are", arguments: [
            (FilesTextViewerFixture.prettyIndented, TestKind.json),
            (.prettyTruncated, TestKind.json),
            (.prettyCompact, TestKind.text),
        ])
        func indentedInvalidOrOtherKindsAreLeftAlone(fixture: FilesTextViewerFixture, kind: String) throws {
            #expect(try PrettyText.format(text(fixture), kind: kind) == nil)
        }

        @Test("Empty text is left as it is")
        func emptyTextIsLeftAlone() {
            #expect(PrettyText.format("", kind: TestKind.json) == nil)
        }

        @Test("Compact XML is indented, even after a declaration line")
        func compactXMLIsIndented() throws {
            let compact = "<?xml version=\"1.0\"?>\n<root><item id=\"1\">One</item><item id=\"2\">Two</item></root>"
            let pretty = try #require(PrettyText.format(compact, kind: "xml"))

            #expect(pretty.hasPrefix("<?xml version=\"1.0\"?>\n<root>\n"))
            #expect(pretty.contains("\n    <item id=\"1\">One</item>"))
            #expect(PrettyText.format("<root>\n  <a/>\n</root>", kind: "xml") == nil)
            #expect(PrettyText.format("<root><a></root>", kind: "xml") == nil)
        }
    }
#endif
