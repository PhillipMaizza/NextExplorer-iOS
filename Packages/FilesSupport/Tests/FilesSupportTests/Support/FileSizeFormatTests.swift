@testable import FilesSupport
import Foundation
import Localization
import Testing

@MainActor
struct FileSizeFormatTests {
    @Test("Rounded sizes keep three digits at most", arguments: [
        (Int64(824_630_000_000), "825"), (2_200_000_000_000, "22"), (82_440_000_000, "824"),
    ])
    func roundedSizesKeepThreeDigits(bytes: Int64, digits: String) {
        #expect(FileSizeFormat.rounded(bytes).filter(\.isNumber) == digits)
    }

    @Test("Sizes follow the language chosen in the app", arguments: [("en", "2.1 MB"), ("de", "2,1 MB")])
    func sizesFollowTheAppLanguage(language: String, text: String) {
        let size = LocalizationOverride.withLanguage(language) { FileSizeFormat.string(2_100_000) }
        #expect(size.replacing("\u{A0}", with: " ") == text)
    }
}
