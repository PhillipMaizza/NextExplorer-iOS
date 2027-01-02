import Foundation
import TestUtils

enum FilesTextViewerFixture: String, FixtureFile {
    static let bundle = Bundle.module

    case highlighterSample = "highlighter/sample"
    case prettyCompact = "pretty/compact"
    case prettyCompactLaidOut = "pretty/compact-laid-out"
    case prettyEscaped = "pretty/escaped"
    case prettyEscapedLaidOut = "pretty/escaped-laid-out"
    case prettyAccent = "pretty/accent"
    case prettyAccentLaidOut = "pretty/accent-laid-out"
    case prettyCramped = "pretty/cramped"
    case prettyIndented = "pretty/indented"
    case prettyTruncated = "pretty/truncated"

    var fileExtension: String {
        self == .prettyTruncated ? "txt" : "json"
    }
}
