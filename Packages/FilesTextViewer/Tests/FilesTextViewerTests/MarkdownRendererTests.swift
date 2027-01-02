@testable import FilesTextViewer
import Testing

struct MarkdownRendererTests {
    @Test func wrapsOutputInADocumentWithAUTF8Charset() {
        let html = MarkdownRenderer.html(from: "# Title")
        #expect(html.contains("<meta charset=\"utf-8\">"))
        #expect(html.contains("<h1 id=\"title\">Title</h1>"))
    }

    @Test func namesTheAppFontFirstWithoutAnyRemoteFontFetch() {
        let html = MarkdownRenderer.html(from: "# Title")
        #expect(html.contains("font-family: \"Inter Variable\", -apple-system"))
        // The render path must not phone home: no remote stylesheet, no preconnect.
        #expect(!html.contains("fonts.googleapis.com"))
        #expect(!html.contains("fonts.gstatic.com"))
        #expect(!html.contains("<link"))
    }

    @Test func stripsActiveContentFromEmbeddedRawHTML() {
        let html = MarkdownRenderer.html(from: "<script>alert(1)</script><p onclick=\"x()\">hi</p>")
        #expect(!html.contains("<script"))
        #expect(!html.contains("onclick"))
    }

    @Test func nonASCIIRoundTripsIntactRatherThanMojibake() {
        let html = MarkdownRenderer.html(from: "Docker VM — Stacks")
        #expect(html.contains("Docker VM — Stacks"))
        #expect(!html.contains("â€"))
    }

    @Test("Task lists, list numbers and heading links keep what the file says", arguments: [
        ("- [x] done", "<li class=\"task\"><input type=\"checkbox\" disabled checked>"),
        ("- [ ] todo", "<li class=\"task\"><input type=\"checkbox\" disabled>"),
        ("- plain", "<li><p>plain</p>"),
        ("5. five\n6. six", "<ol start=\"5\">"),
        ("1. one", "<ol>"),
        ("## Set up & Run!", "<h2 id=\"set-up--run\">"),
        ("## Übersicht", "<h2 id=\"übersicht\">"),
        ("# Notes\n# Notes", "<h1 id=\"notes-1\">"),
    ])
    func keepsTheContent(markdown: String, html: String) {
        #expect(MarkdownRenderer.html(from: markdown).contains(html))
    }

    @Test func rendersTableCellsAsTextNotALazySequenceDump() {
        let markdown = """
        | Host | Value |
        | ---- | ----- |
        | cpu  | 8     |
        """
        let html = MarkdownRenderer.html(from: markdown)
        #expect(html.contains("<th>Host</th>"))
        #expect(html.contains("<td>cpu</td>"))
        #expect(!html.contains("LazyMapSequence"))
        #expect(!html.contains("MarkupChildren"))
    }
}
