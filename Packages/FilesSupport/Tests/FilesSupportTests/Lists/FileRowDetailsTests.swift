@testable import FilesSupport
import Testing

struct FileRowDetailsTests {
    @Test("Size and date share a line, or take one each")
    func bothValues() {
        let details = FileRowDetails(size: "48 MB", date: "22 Dec")
        #expect(details.onOneLine == "48 MB\u{00A0}· 22 Dec")
        #expect(details.onTwoLines == "48 MB\n22 Dec")
    }

    @Test("A folder without a size shows its date and has nothing to split")
    func dateAlone() {
        let details = FileRowDetails(size: nil, date: "22 Dec")
        #expect(details.onOneLine == "22 Dec")
        #expect(details.onTwoLines == nil)
    }
}
