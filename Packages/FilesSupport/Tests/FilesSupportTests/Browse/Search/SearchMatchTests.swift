import CoreModels
import FilesSupport
import Testing
import TestUtils

struct SearchMatchTests {
    @Test(
        "a contiguous run matches anywhere in the name, ignoring case and the query's outer spaces",
        arguments: [
            ("cat", SampleName.vacationJPG),
            (".jpg", SampleName.vacationJPG),
            ("VACATION", SampleName.vacationJPG),
            ("vacation", "VACATION.JPG"),
            ("Cat", "vaCATion.jpg"),
            ("", SampleName.vacationJPG),
            (TestValue.blank, SampleName.vacationJPG),
            ("", ""),
            ("  cat  ", SampleName.vacationJPG),
            ("日本", "日本語ファイル"),
            ("📷", "vacation📷.jpg"),
        ]
    )
    func matches(query: String, name: String) {
        #expect(SearchMatch.matches(query: query, in: name))
    }

    /// The backend `.includes` contract: only a contiguous run counts, not a command palette style
    /// subsequence.
    @Test("a scattered subsequence does not match", arguments: ["vjpg", "vcto"])
    func scatteredSubsequence(query: String) {
        #expect(!SearchMatch.matches(query: query, in: SampleName.vacationJPG))
    }
}
