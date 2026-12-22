@testable import FilesSupport
import Foundation
import Testing

@MainActor
struct FileSizeFormatTests {
    @Test("Rounded sizes keep three digits at most", arguments: [
        (Int64(824_630_000_000), "825"), (2_200_000_000_000, "22"), (82_440_000_000, "824"),
    ])
    func roundedSizesKeepThreeDigits(bytes: Int64, digits: String) {
        #expect(FileSizeFormat.rounded(bytes).filter(\.isNumber) == digits)
    }
}
