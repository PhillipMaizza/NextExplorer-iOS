import Foundation
import NXTFoundation
import Testing

struct URLFileByteCountTests {
    @Test func matchesTheOldResourceValuesRead() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("fileByteCountFixture.bin")
        try Data(count: 1234).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(url.fileByteCount == 1234)
        #expect(url.fileByteCount == (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize.map(Int64.init))
    }

    @Test func isNilForAMissingFile() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("fileByteCountMissing.bin")
        #expect(url.fileByteCount == nil)
    }
}
