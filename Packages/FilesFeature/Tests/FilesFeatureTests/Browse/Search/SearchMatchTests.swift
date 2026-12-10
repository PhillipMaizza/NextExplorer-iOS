import CoreModels
@testable import FilesFeature
import Testing
import TestUtils

struct SearchMatchTests {
    // MARK: Happy path

    @Test
    func contiguousSubstringMatchesAnywhereInTheName() {
        #expect(SearchMatch.matches(query: "cat", in: SampleName.vacationJPG))
        #expect(SearchMatch.matches(query: ".jpg", in: SampleName.vacationJPG))
    }

    @Test
    func isCaseInsensitive() {
        #expect(SearchMatch.matches(query: "VACATION", in: SampleName.vacationJPG))
        #expect(SearchMatch.matches(query: "vacation", in: "VACATION.JPG"))
        #expect(SearchMatch.matches(query: "Cat", in: "vaCATion.jpg"))
    }

    // MARK: Error / no match path

    @Test
    func aScatteredSubsequenceDoesNotMatch() {
        // Matches the backend `.includes` contract: only a contiguous run counts, not a
        // command palette style subsequence.
        #expect(!SearchMatch.matches(query: "vjpg", in: SampleName.vacationJPG))
        #expect(!SearchMatch.matches(query: "vcto", in: SampleName.vacationJPG))
    }

    // MARK: Edge cases

    @Test
    func emptyOrWhitespaceQueryMatchesAnything() {
        #expect(SearchMatch.matches(query: "", in: SampleName.vacationJPG))
        #expect(SearchMatch.matches(query: TestValue.blank, in: SampleName.vacationJPG))
        #expect(SearchMatch.matches(query: "", in: ""))
    }

    @Test
    func leadingAndTrailingWhitespaceIsTrimmedBeforeMatching() {
        #expect(SearchMatch.matches(query: "  cat  ", in: SampleName.vacationJPG))
    }

    @Test
    func unicodeAndEmojiSubstringsMatch() {
        #expect(SearchMatch.matches(query: "日本", in: "日本語ファイル"))
        #expect(SearchMatch.matches(query: "📷", in: "vacation📷.jpg"))
    }
}
