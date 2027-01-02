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

    @Test("A file at the limit reads and one byte over is too large")
    func limit() async throws {
        let bytes = Data(Constants.content.utf8)
        let url = try write(bytes)
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(try await PickedFileClient.liveValue.read(url, bytes.count) == bytes)
        await #expect(throws: PickedFileError.tooLarge) {
            try await PickedFileClient.liveValue.read(url, bytes.count - 1)
        }
    }

    @Test("Without a limit any file reads")
    func unlimited() async throws {
        let bytes = Data(Constants.content.utf8)
        let url = try write(bytes)
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(try await PickedFileClient.liveValue.read(url, nil) == bytes)
    }

    @Test("A missing file is unreadable, with or without a limit", arguments: [nil, 10])
    func missing(maxBytes: Int?) async {
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name())
        await #expect(throws: PickedFileError.unreadable) {
            try await PickedFileClient.liveValue.read(missing, maxBytes)
        }
    }
}
