@testable import FilesSupport
import Testing

struct FileRowDetailsTests {
    private struct Case: Sendable, CustomTestStringConvertible {
        let size: String?
        let oneLine: String
        let twoLines: String?

        var testDescription: String {
            size ?? "no size"
        }
    }

    @Test("Size and date share a line, or take one each; without a size there is nothing to split", arguments: [
        Case(size: "48 MB", oneLine: "48 MB\u{00A0}· 22 Dec", twoLines: "48 MB\n22 Dec"),
        Case(size: nil, oneLine: "22 Dec", twoLines: nil),
    ])
    private func lines(testCase: Case) {
        let details = FileRowDetails(size: testCase.size, date: "22 Dec")
        #expect(details.onOneLine == testCase.oneLine)
        #expect(details.onTwoLines == testCase.twoLines)
    }
}
