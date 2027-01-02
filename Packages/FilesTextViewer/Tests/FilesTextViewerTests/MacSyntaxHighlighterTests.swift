#if os(macOS)
    import AppKit
    @testable import FilesTextViewer
    import Foundation
    import Testing
    import TestUtils

    struct MacSyntaxHighlighterTests {
        @Test
        func swiftSourceGetsKeywordAndStringSpans() throws {
            let source = "let greeting = \"hi\""
            let language = try #require(MacSyntaxLanguage.forKind(TestKind.swift))

            let spans = MacSyntaxHighlighter.spans(for: source, language: language)
            let text = source as NSString

            #expect(spans.contains { $0.capture.hasPrefix("keyword") && text.substring(with: $0.range) == "let" })
            #expect(spans.contains { $0.capture.hasPrefix("string") && text.substring(with: $0.range).contains("hi") })
        }

        @Test
        func typeScriptLayersOverJavaScriptQueries() throws {
            let language = try #require(MacSyntaxLanguage.forKind("ts"))
            #expect(language.queryURLs.count == 2)
            #expect(!MacSyntaxHighlighter.spans(for: "const n: number = 1", language: language).isEmpty)
        }

        @Test("An ordinary variable keeps the text colour; a constant and a class do not", arguments: [
            ("js", "total = MAX_SIZE + new Foo()", "total", false),
            ("js", "total = MAX_SIZE + new Foo()", "MAX_SIZE", true),
            ("js", "total = MAX_SIZE + new Foo()", "Foo", true),
            ("ts", "const total: number = 1", "total", false),
            ("py", "total = MAX_SIZE", "total", false),
            ("py", "total = MAX_SIZE", "MAX_SIZE", true),
        ])
        func identifiersAreColouredByTheirShape(
            kind: String, source: String, word: String, isColoured: Bool
        ) throws {
            let language = try #require(MacSyntaxLanguage.forKind(kind))
            let range = (source as NSString).range(of: word)
            let colours = MacSyntaxHighlighter.spans(for: source, language: language)
                .filter { $0.range == range }
                .compactMap { MacSyntaxHighlighter.color(forCapture: $0.capture) }
            #expect(!colours.isEmpty == isColoured)
        }

        @Test("Painting again after an edit touches only the part that looks different")
        func repaintingTouchesOnlyWhatChanged() throws {
            let language = try #require(MacSyntaxLanguage.forKind(TestKind.swift))
            let storage = NSTextStorage(string: "let first = 1\nlet last = 2")
            let recorder = PaintRecorder()
            storage.delegate = recorder
            MacSyntaxHighlighter.paint(MacSyntaxHighlighter.spans(for: storage.string, language: language), on: storage)
            let keyword = MacSyntaxHighlighter.color(forCapture: "keyword")
            #expect(storage.attribute(.foregroundColor, at: 14, effectiveRange: nil) as? NSColor == keyword)

            recorder.ranges = []
            MacSyntaxHighlighter.paint(MacSyntaxHighlighter.spans(for: storage.string, language: language), on: storage)
            #expect(recorder.ranges.isEmpty)

            storage.replaceCharacters(in: NSRange(location: 0, length: 1), with: "s")
            recorder.ranges = []
            MacSyntaxHighlighter.paint(MacSyntaxHighlighter.spans(for: storage.string, language: language), on: storage)
            #expect(recorder.ranges == [NSRange(location: 0, length: 3)])
            #expect(storage.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor == .labelColor)
        }

        @Test
        func oversizedDocumentsAreNotParsed() throws {
            let language = try #require(MacSyntaxLanguage.forKind(TestKind.json))
            let huge = String(repeating: "1", count: MacSyntaxHighlighter.maxHighlightedLength + 1)
            #expect(MacSyntaxHighlighter.spans(for: huge, language: language).isEmpty)
        }

        @Test("Syntax highlighting stays the same once its queries are cached")
        func syntaxHighlightingStaysTheSameOnceItsQueriesAreCached() throws {
            let language = try #require(MacSyntaxLanguage.forKind(TestKind.json))
            let sample = try FilesTextViewerFixture.highlighterSample.string()
            let first = MacSyntaxHighlighter.spans(for: sample, language: language)
            let second = MacSyntaxHighlighter.spans(for: sample, language: language)
            #expect(!first.isEmpty)
            #expect(first.map(\.range) == second.map(\.range))
        }

        @Test("A language's query is compiled once, and languages that share query files keep their own")
        func compilesEachLanguagesQueryOnce() throws {
            let typeScript = try #require(MacSyntaxLanguage.forKind("ts"))
            let tsx = try #require(MacSyntaxLanguage.forKind("tsx"))
            let query = try #require(MacSyntaxHighlighter.query(for: typeScript))

            #expect(MacSyntaxHighlighter.query(for: typeScript) == query)
            #expect(MacSyntaxHighlighter.query(for: tsx) != query)
        }
    }

    private final class PaintRecorder: NSObject, NSTextStorageDelegate {
        var ranges: [NSRange] = []

        func textStorage(
            _: NSTextStorage,
            didProcessEditing _: NSTextStorageEditActions,
            range editedRange: NSRange,
            changeInLength _: Int
        ) {
            ranges.append(editedRange)
        }
    }
#endif
