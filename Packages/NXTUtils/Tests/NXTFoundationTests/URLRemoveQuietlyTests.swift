import Foundation
import NXTFoundation
import Testing

struct URLRemoveQuietlyTests {
    @Test func removesAnExistingFile() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("removeQuietlyFixture.bin")
        try Data(count: 1).write(to: url)
        url.removeQuietly()
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }

    @Test func doesNothingForAMissingFile() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("removeQuietlyMissing.bin")
        url.removeQuietly()
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }
}
