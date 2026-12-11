@testable import FilesClient
import Foundation
import Testing
import TestUtils

@Suite("PickedFileClient")
struct PickedFileClientTests {
    private enum Constants {
        static let content = "picked"
    }

    private func write(_ bytes: Data) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name())
        try bytes.write(to: url)
        return url
    }

    @Test("A file at the limit reads and one byte over reads as nothing", arguments: [
        (Constants.content.utf8.count, true),
        (Constants.content.utf8.count - 1, false),
    ])
    func limit(maxBytes: Int, isRead: Bool) async throws {
        let url = try write(Data(Constants.content.utf8))
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(await PickedFileClient.liveValue.read(url, maxBytes) == (isRead ? Data(Constants.content.utf8) : nil))
    }

    @Test("Without a limit any file reads, and a missing file reads as nothing")
    func unlimitedAndMissing() async throws {
        let url = try write(Data(Constants.content.utf8))
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(await PickedFileClient.liveValue.read(url, nil) == Data(Constants.content.utf8))
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name())
        #expect(await PickedFileClient.liveValue.read(missing, nil) == nil)
        #expect(await PickedFileClient.liveValue.read(missing, 10) == nil)
    }
}
