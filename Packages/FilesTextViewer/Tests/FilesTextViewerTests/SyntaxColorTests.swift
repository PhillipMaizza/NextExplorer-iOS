#if os(macOS)
    import DesignSystem
    @testable import FilesTextViewer
    import SwiftUI
    import Testing
    import TestUtils

    @Suite("Code colours")
    @MainActor
    struct SyntaxColorTests {
        @Test("every code colour stays readable on the page", arguments: [ColorScheme.light, .dark], [
            "keyword", "string", "number", "comment", "function", "type", "property", "text.title", "text.uri",
        ])
        func readable(scheme: ColorScheme, capture: String) throws {
            let color = try #require(MacSyntaxHighlighter.color(forCapture: capture))
            #expect(Color(nsColor: color).contrast(on: .regularCard, in: scheme) >= 4.5)
        }
    }
#endif
