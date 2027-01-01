@testable import FilesClient
import Foundation
import Testing
import TestUtils

struct FileProtectionTests {
    @Test func createsTheFolderAndExcludesItFromBackup() throws {
        let root = try temporaryFolder()
        let directory = root.appendingPathComponent("a/b", isDirectory: true)
        #expect(FileProtection.createHardenedDirectory(at: directory))
        #expect(try directory.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true)
    }

    @Test func failsWhenAFileBlocksThePath() throws {
        let root = try temporaryFolder()
        let blocker = root.appendingPathComponent("file")
        try Data().write(to: blocker)
        #expect(!FileProtection.createHardenedDirectory(at: blocker.appendingPathComponent("child")))
    }
}
