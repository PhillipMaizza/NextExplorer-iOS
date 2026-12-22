@testable import FilesSettings
import Testing

struct OpenSourceLicenseTests {
    private func reflowed(_ text: String) -> String {
        OpenSourceLicense(name: "", licenseName: "", text: text).reflowedText
    }

    @Test("Lines of one paragraph become one line, paragraphs stay apart")
    func paragraphsAreJoined() {
        #expect(reflowed("Permission is\nhereby granted\n\nThe software") ==
            "Permission is hereby granted\n\nThe software")
    }

    @Test("Rules of dashes go, a heading in capitals keeps its own line")
    func headingsKeepTheirLine() {
        #expect(reflowed("-----\nPREAMBLE\nThe goals\nare") == "PREAMBLE\nThe goals are")
    }

    @Test("No license loses a word", arguments: OpenSourceLicense.all.indices)
    func everyWordStays(index: Int) {
        let license = OpenSourceLicense.all[index]
        let words = license.text.split(separator: "\n")
            .filter { !$0.allSatisfy { $0 == "-" } }
            .flatMap { $0.split(whereSeparator: \.isWhitespace) }
        #expect(license.reflowedText.split(whereSeparator: \.isWhitespace) == words)
    }
}
