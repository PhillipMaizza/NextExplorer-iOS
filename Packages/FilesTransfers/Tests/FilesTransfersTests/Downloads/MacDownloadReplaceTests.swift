#if os(macOS)
    @testable import FilesTransfers
    import Foundation
    import Testing
    import TestUtils

    struct MacDownloadReplaceTests {
        @Test func aSaveToANewPathCopiesAndThenReplaces() throws {
            let source = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name())
            let destination = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name())
            try Data(TestFile.aText.utf8).write(to: source)
            defer {
                try? FileManager.default.removeItem(at: source)
                try? FileManager.default.removeItem(at: destination)
            }

            try MacDownloadSaving.copy(source, to: destination)
            #expect(try Data(contentsOf: destination) == Data(TestFile.aText.utf8))
            try MacDownloadSaving.move(source, to: destination)
            #expect(try Data(contentsOf: destination) == Data(TestFile.aText.utf8))
            #expect(!FileManager.default.fileExists(atPath: source.path))
        }

        @Test func aFailedSaveKeepsTheFileAlreadyThere() throws {
            let destination = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name())
            let missing = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name())
            try Data(TestFile.aText.utf8).write(to: destination)
            defer { try? FileManager.default.removeItem(at: destination) }

            #expect(throws: (any Error).self) { try MacDownloadSaving.copy(missing, to: destination) }
            #expect(throws: (any Error).self) { try MacDownloadSaving.move(missing, to: destination) }
            #expect(try Data(contentsOf: destination) == Data(TestFile.aText.utf8))
        }
    }
#endif
