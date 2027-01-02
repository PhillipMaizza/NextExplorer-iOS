import DesignSystem
import Markdown

public enum MarkdownRenderer {
    public static func html(from markdown: String) -> String {
        """
        <!DOCTYPE html>
        <html>
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <style>\(documentCSS)</style>
        </head>
        <body>
        \(numberingRepeatedHeadings(render(Document(parsing: markdown))))
        </body>
        </html>
        """
    }

    /// Without an explicit charset WebKit guesses Latin-1 for a bare fragment and mangles every
    /// non ASCII byte (em dashes turn into "\u{00E2}\u{20AC}\u{201D}"). The rest is just enough
    /// to make the page readable: the app's own font first (Inter, never fetched from the web, so
    /// the system stack takes over where the page cannot see the bundled copy), with sane width
    /// and visible table borders. `body`'s font family is the lowest specificity rule in the
    /// document, so a `<style>` block inside the Markdown source still wins the cascade.
    private static let documentCSS = """
    :root { color-scheme: light dark; }
    body {
      font-family: "\(DesignSystemFonts.familyName)", -apple-system, system-ui, sans-serif;
      font-size: 17px; line-height: 1.5; margin: 16px; overflow-wrap: break-word;
    }
    @supports (-webkit-touch-callout: none) {
      body { font: -apple-system-body; font-family: "\(DesignSystemFonts.familyName)", -apple-system; line-height: 1.5; }
    }
    pre { overflow-x: auto; padding: 12px; background: rgba(127,127,127,0.15); border-radius: 6px; }
    code { font-family: ui-monospace, monospace; }
    pre code { background: none; }
    table { border-collapse: collapse; display: block; overflow-x: auto; }
    th, td { border: 1px solid rgba(127,127,127,0.4); padding: 6px 10px; text-align: left; }
    blockquote { margin: 0; padding-left: 12px; border-left: 3px solid rgba(127,127,127,0.4); }
    img { max-width: 100%; height: auto; }
    li.task { list-style: none; margin-left: -1.4em; }
    li.task > p { display: inline; }
    """

    private static func render(_ markup: Markup) -> String {
        switch markup {
        case let node as Paragraph: return "<p>\(renderChildren(node))</p>\n"
        case let node as Heading: return "<h\(node.level) id=\"\(slug(node.plainText))\">\(renderChildren(node))</h\(node.level)>\n"
        case let node as Text: return escaped(node.string)
        case let node as Emphasis: return "<em>\(renderChildren(node))</em>"
        case let node as Strong: return "<strong>\(renderChildren(node))</strong>"
        case let node as Strikethrough: return "<del>\(renderChildren(node))</del>"
        case let node as InlineCode: return "<code>\(escaped(node.code))</code>"
        case let node as CodeBlock:
            let languageClass = node.language.map { " class=\"language-\(escapedAttribute($0))\"" } ?? ""
            return "<pre><code\(languageClass)>\(escaped(node.code))</code></pre>\n"
        case let node as BlockQuote: return "<blockquote>\(renderChildren(node))</blockquote>\n"
        case let node as Link:
            let destination = node.destination.map { " href=\"\(escapedAttribute($0))\"" } ?? ""
            return "<a\(destination)>\(renderChildren(node))</a>"
        case let node as Image:
            let source = escapedAttribute(node.source ?? "")
            let alt = escapedAttribute(renderChildren(node))
            return "<img src=\"\(source)\" alt=\"\(alt)\">"
        case is LineBreak: return "<br>\n"
        case is SoftBreak: return "\n"
        case is ThematicBreak: return "<hr>\n"
        case let node as UnorderedList: return "<ul>\n\(renderChildren(node))</ul>\n"
        case let node as OrderedList:
            let start = node.startIndex == 1 ? "" : " start=\"\(node.startIndex)\""
            return "<ol\(start)>\n\(renderChildren(node))</ol>\n"
        case let node as ListItem: return listItem(node)
        case let node as Table: return "<table>\n\(renderChildren(node))</table>\n"
        case let node as Table.Head:
            let cells = Array(node.cells).map { "<th>\(render($0))</th>" }.joined()
            return "<thead><tr>\(cells)</tr></thead>\n"
        case let node as Table.Body: return "<tbody>\n\(renderChildren(node))</tbody>\n"
        case let node as Table.Row:
            let cells = Array(node.cells).map { "<td>\(render($0))</td>" }.joined()
            return "<tr>\(cells)</tr>\n"
        case let node as HTMLBlock: return sanitizedHTML(node.rawHTML)
        case let node as InlineHTML: return sanitizedHTML(node.rawHTML)
        default: return renderChildren(markup)
        }
    }

    private static func listItem(_ node: ListItem) -> String {
        guard let checkbox = node.checkbox else { return "<li>\(renderChildren(node))</li>\n" }
        let state = checkbox == .checked ? " checked" : ""
        return "<li class=\"task\"><input type=\"checkbox\" disabled\(state)>\(renderChildren(node))</li>\n"
    }

    private static func slug(_ title: String) -> String {
        String(title.lowercased().compactMap { character in
            if character == " " {
                "-"
            } else if character.isLetter || character.isNumber || character == "-" || character == "_" {
                character
            } else {
                nil
            }
        })
    }

    private static func numberingRepeatedHeadings(_ html: String) -> String {
        var seen: [Substring: Int] = [:]
        return html.replacing(/(<h[1-6] id=")([^"]*)/) { match in
            let count = seen[match.output.2, default: 0]
            seen[match.output.2] = count + 1
            return count == 0 ? String(match.output.0) : "\(match.output.1)\(match.output.2)-\(count)"
        }
    }

    private static func renderChildren(_ markup: Markup) -> String {
        markup.children.map { render($0) }.joined()
    }

    /// Markdown may embed raw HTML. The rendered page already runs with JavaScript disabled
    /// (`HTMLWebView`), but strip the executable/embedding elements and inline event handlers
    /// anyway so a hostile `.md` can't smuggle active content through the render path.
    private static func sanitizedHTML(_ raw: String) -> String {
        var result = raw
        for pattern in [
            #"(?is)<script\b[^>]*>.*?</script\s*>"#,
            #"(?is)<style\b[^>]*>.*?</style\s*>"#,
            #"(?is)<(script|style|iframe|object|embed|link|meta|base|form)\b[^>]*/?>"#,
            #"(?is)</\s*(iframe|object|embed|form)\s*>"#,
            #"(?i)\son\w+\s*=\s*"[^"]*""#,
            #"(?i)\son\w+\s*=\s*'[^']*'"#,
            #"(?i)\son\w+\s*=\s*[^\s>]+"#,
            #"(?i)(href|src)\s*=\s*"\s*javascript:[^"]*""#,
            #"(?i)(href|src)\s*=\s*'\s*javascript:[^']*'"#,
        ] {
            result = result.replacingOccurrences(of: pattern, with: "", options: .regularExpression)
        }
        return result
    }

    private static func escaped(_ string: String) -> String {
        string
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }

    private static func escapedAttribute(_ string: String) -> String {
        escaped(string).replacingOccurrences(of: "\"", with: "&quot;")
    }
}
