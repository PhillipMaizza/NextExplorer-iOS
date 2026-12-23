import Foundation

enum HTMLViewport {
    private static let tag = #"<meta name="viewport" content="width=device-width, initial-scale=1">"#
    private static let existing = #"<meta[^>]*name\s*=\s*["']?viewport"#
    private static let anchors = ["<head(\\s[^>]*)?>", "<html[^>]*>", "<!doctype[^>]*>"]

    static func added(to html: String) -> String {
        guard match(existing, in: html) == nil else { return html }
        let start = anchors.lazy.compactMap { match($0, in: html)?.upperBound }.first ?? html.startIndex
        return html.replacingCharacters(in: start ..< start, with: tag)
    }

    private static func match(_ pattern: String, in html: String) -> Range<String.Index>? {
        html.range(of: pattern, options: [.regularExpression, .caseInsensitive])
    }
}
