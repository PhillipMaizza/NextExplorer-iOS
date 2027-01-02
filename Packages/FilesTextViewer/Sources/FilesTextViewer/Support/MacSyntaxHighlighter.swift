#if os(macOS)
    import AppKit
    import Dependencies
    import DesignSystem
    import Foundation
    import SwiftUI
    import TreeSitter
    import TreeSitterBash
    import TreeSitterBashQueries
    import TreeSitterC
    import TreeSitterCPP
    import TreeSitterCPPQueries
    import TreeSitterCQueries
    import TreeSitterCSharp
    import TreeSitterCSharpQueries
    import TreeSitterCSS
    import TreeSitterCSSQueries
    import TreeSitterGo
    import TreeSitterGoQueries
    import TreeSitterHTML
    import TreeSitterHTMLQueries
    import TreeSitterJava
    import TreeSitterJavaQueries
    import TreeSitterJavaScript
    import TreeSitterJavaScriptQueries
    import TreeSitterJSON
    import TreeSitterJSONQueries
    import TreeSitterMarkdown
    import TreeSitterMarkdownQueries
    import TreeSitterPHP
    import TreeSitterPHPQueries
    import TreeSitterPython
    import TreeSitterPythonQueries
    import TreeSitterRuby
    import TreeSitterRubyQueries
    import TreeSitterRust
    import TreeSitterRustQueries
    import TreeSitterSCSS
    import TreeSitterSCSSQueries
    import TreeSitterSQL
    import TreeSitterSQLQueries
    import TreeSitterSwift
    import TreeSitterSwiftQueries
    import TreeSitterTOML
    import TreeSitterTOMLQueries
    import TreeSitterTSX
    import TreeSitterTSXQueries
    import TreeSitterTypeScript
    import TreeSitterTypeScriptQueries
    import TreeSitterYAML
    import TreeSitterYAMLQueries

    /// A tree sitter grammar plus its highlight queries. TypeScript, TSX, SCSS and C++ layer their
    /// queries over the language they extend, the same way Runestone composes them on iOS.
    struct MacSyntaxLanguage: @unchecked Sendable {
        let language: UnsafePointer<TSLanguage>?
        let queryURLs: [URL]

        init(_ language: UnsafePointer<TSLanguage>?, _ queryURLs: [URL]) {
            self.language = language
            self.queryURLs = queryURLs
        }

        static func forKind(_ kind: String) -> MacSyntaxLanguage? {
            guard let language = CodeLanguage(kind: kind) else { return nil }
            return MacSyntaxLanguage(grammar(of: language), highlightQueries(of: language))
        }

        private static func grammar(of language: CodeLanguage) -> UnsafePointer<TSLanguage>? {
            switch language {
            case .json: tree_sitter_json()
            case .javaScript: tree_sitter_javascript()
            case .typeScript: tree_sitter_typescript()
            case .tsx: tree_sitter_tsx()
            case .html: tree_sitter_html()
            case .css: tree_sitter_css()
            case .scss: tree_sitter_scss()
            case .python: tree_sitter_python()
            case .ruby: tree_sitter_ruby()
            case .php: tree_sitter_php()
            case .go: tree_sitter_go()
            case .rust: tree_sitter_rust()
            case .java: tree_sitter_java()
            case .c: tree_sitter_c()
            case .cpp: tree_sitter_cpp()
            case .cSharp: tree_sitter_c_sharp()
            case .sql: tree_sitter_sql()
            case .yaml: tree_sitter_yaml()
            case .toml: tree_sitter_toml()
            case .markdown: tree_sitter_markdown()
            case .bash: tree_sitter_bash()
            case .swift: tree_sitter_swift()
            }
        }

        private static func highlightQueries(of language: CodeLanguage) -> [URL] {
            let javaScript = TreeSitterJavaScriptQueries.Query.highlightsFileURL
            let typeScript = TreeSitterTypeScriptQueries.Query.highlightsFileURL
            let css = TreeSitterCSSQueries.Query.highlightsFileURL
            let c = TreeSitterCQueries.Query.highlightsFileURL
            return switch language {
            case .json: [TreeSitterJSONQueries.Query.highlightsFileURL]
            case .javaScript: [javaScript]
            case .typeScript: [javaScript, typeScript]
            case .tsx: [javaScript, typeScript, TreeSitterTSXQueries.Query.highlightsFileURL]
            case .html: [TreeSitterHTMLQueries.Query.highlightsFileURL]
            case .css: [css]
            case .scss: [css, TreeSitterSCSSQueries.Query.highlightsFileURL]
            case .python: [TreeSitterPythonQueries.Query.highlightsFileURL]
            case .ruby: [TreeSitterRubyQueries.Query.highlightsFileURL]
            case .php: [TreeSitterPHPQueries.Query.highlightsFileURL]
            case .go: [TreeSitterGoQueries.Query.highlightsFileURL]
            case .rust: [TreeSitterRustQueries.Query.highlightsFileURL]
            case .java: [TreeSitterJavaQueries.Query.highlightsFileURL]
            case .c: [c]
            case .cpp: [c, TreeSitterCPPQueries.Query.highlightsFileURL]
            case .cSharp: [TreeSitterCSharpQueries.Query.highlightsFileURL]
            case .sql: [TreeSitterSQLQueries.Query.highlightsFileURL]
            case .yaml: [TreeSitterYAMLQueries.Query.highlightsFileURL]
            case .toml: [TreeSitterTOMLQueries.Query.highlightsFileURL]
            case .markdown: [TreeSitterMarkdownQueries.Query.highlightsFileURL]
            case .bash: [TreeSitterBashQueries.Query.highlightsFileURL]
            case .swift: [TreeSitterSwiftQueries.Query.highlightsFileURL]
            }
        }
    }

    struct MacSyntaxSpan: Sendable {
        let range: NSRange
        let capture: String
    }

    /// Runs a language's highlight queries over a document. Pure and synchronous: callers run it
    /// off the main actor and apply the spans afterwards.
    enum MacSyntaxHighlighter {
        /// Past this the editor stays plain text rather than parsing a huge file on every edit.
        static let maxHighlightedLength = 1_000_000

        static func spans(for text: String, language: MacSyntaxLanguage) -> [MacSyntaxSpan] {
            let utf16 = Array(text.utf16)
            guard !utf16.isEmpty, utf16.count <= maxHighlightedLength,
                  let grammar = language.language,
                  let parser = ts_parser_new()
            else { return [] }
            defer { ts_parser_delete(parser) }
            guard ts_parser_set_language(parser, grammar) else { return [] }

            let tree = parse(utf16, parser: parser)
            guard let tree else { return [] }
            defer { ts_tree_delete(tree) }

            let source = querySource(for: language.queryURLs)
            var errorOffset: UInt32 = 0
            var errorType = TSQueryErrorNone
            let query = source.withCString { pointer in
                ts_query_new(grammar, pointer, UInt32(strlen(pointer)), &errorOffset, &errorType)
            }
            guard let query else { return [] }
            defer { ts_query_delete(query) }
            guard let cursor = ts_query_cursor_new() else { return [] }
            defer { ts_query_cursor_delete(cursor) }
            ts_query_cursor_exec(cursor, query, ts_tree_root_node(tree))

            return captureSpans(cursor: cursor, query: query, text: utf16)
        }

        private static func parse(_ utf16: [UInt16], parser: OpaquePointer) -> OpaquePointer? {
            utf16.withUnsafeBufferPointer { buffer in
                buffer.baseAddress.flatMap { base in
                    ts_parser_parse_string_encoding(
                        parser, nil,
                        UnsafeRawPointer(base).assumingMemoryBound(to: CChar.self),
                        UInt32(buffer.count * MemoryLayout<UInt16>.size),
                        TSInputEncodingUTF16
                    )
                }
            }
        }

        private static func captureSpans(
            cursor: OpaquePointer, query: OpaquePointer, text: [UInt16]
        ) -> [MacSyntaxSpan] {
            var predicates = MacSyntaxPredicates(query: query, text: text)
            var spans: [MacSyntaxSpan] = []
            var match = TSQueryMatch()
            var captureIndex: UInt32 = 0
            while ts_query_cursor_next_capture(cursor, &match, &captureIndex) {
                guard predicates.accept(match) else { continue }
                let capture = match.captures[Int(captureIndex)]
                var nameLength: UInt32 = 0
                guard let namePointer = ts_query_capture_name_for_id(query, capture.index, &nameLength)
                else { continue }
                let name = String(
                    decoding: UnsafeRawBufferPointer(start: namePointer, count: Int(nameLength)),
                    as: UTF8.self
                )
                // UTF16 input, so byte offsets are exactly twice the NSString offsets.
                let start = Int(ts_node_start_byte(capture.node)) / 2
                let end = Int(ts_node_end_byte(capture.node)) / 2
                guard end > start else { continue }
                spans.append(MacSyntaxSpan(range: NSRange(location: start, length: end - start), capture: name))
            }
            return spans
        }

        /// The query files ship in the bundle and never change, so each set is read from disk
        /// once rather than on every rehighlight while typing.
        private static let querySources = LockIsolated<[[URL]: String]>([:])

        private static func querySource(for urls: [URL]) -> String {
            if let cached = querySources.value[urls] {
                return cached
            }
            let source = urls.compactMap { try? String(contentsOf: $0, encoding: .utf8) }.joined(separator: "\n")
            querySources.withValue { $0[urls] = source }
            return source
        }

        static func paint(_ spans: [MacSyntaxSpan], on storage: NSTextStorage) {
            let (palette, wanted) = colorIndexes(of: spans, length: storage.length)
            var changes: [(range: NSRange, color: NSColor)] = []
            storage.enumerateAttribute(
                .foregroundColor, in: NSRange(location: 0, length: storage.length),
                options: .longestEffectiveRangeNotRequired
            ) { current, range, _ in
                var start = range.location
                while start < NSMaxRange(range) {
                    let index = wanted[start]
                    var end = start + 1
                    while end < NSMaxRange(range), wanted[end] == index {
                        end += 1
                    }
                    if current as? NSColor != palette[index] {
                        changes.append((NSRange(location: start, length: end - start), palette[index]))
                    }
                    start = end
                }
            }
            guard !changes.isEmpty else { return }
            storage.beginEditing()
            for change in changes {
                storage.addAttribute(.foregroundColor, value: change.color, range: change.range)
            }
            storage.endEditing()
        }

        private static func colorIndexes(
            of spans: [MacSyntaxSpan], length: Int
        ) -> (palette: [NSColor], indexes: [Int]) {
            var palette = [NSColor.labelColor]
            var known: [String: Int] = [:]
            var indexes = [Int](repeating: 0, count: length)
            for span in spans where NSMaxRange(span.range) <= length {
                if known[span.capture] == nil {
                    let color = color(forCapture: span.capture)
                    known[span.capture] = color == nil ? 0 : palette.count
                    palette += [color].compactMap(\.self)
                }
                guard let index = known[span.capture], index > 0 else { continue }
                for position in span.range.location ..< NSMaxRange(span.range) {
                    indexes[position] = index
                }
            }
            return (palette, indexes)
        }

        private static let keyword = NSColor(Color.syntaxKeyword)
        private static let string = NSColor(Color.syntaxString)
        private static let number = NSColor(Color.syntaxNumber)
        private static let comment = NSColor(Color.syntaxComment)
        private static let function = NSColor(Color.syntaxFunction)
        private static let type = NSColor(Color.syntaxType)
        private static let property = NSColor(Color.syntaxProperty)
        private static let link = NSColor(Color.syntaxLink)

        static func color(forCapture capture: String) -> NSColor? {
            let root = capture.split(separator: ".").first.map(String.init) ?? capture
            switch root {
            case "keyword", "conditional", "repeat", "include", "exception": return keyword
            case "string", "character": return string
            case "number", "float", "boolean", "constant": return number
            case "comment": return comment
            case "function", "method", "constructor": return function
            case "type", "namespace", "module": return type
            case "property", "attribute", "tag", "label", "field": return property
            case "escape", "punctuation.special", "operator": return nil
            case "variable" where capture.hasPrefix("variable.builtin"): return property
            case "text" where capture.hasPrefix("text.title"): return keyword
            case "text" where capture.hasPrefix("text.uri") || capture.hasPrefix("text.reference"): return link
            default: return nil
            }
        }
    }
#endif
