@testable import FilesClient
import Foundation
import Testing

@Suite("Storage root under test")
struct StorageRootTests {
    @Test
    func theApplicationSupportRootIsATemporaryFolder() throws {
        let root = try #require(StorageRoot.applicationSupport())
        let realRoot = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: false
        )
        #expect(root.path.hasPrefix(URL.temporaryDirectory.path))
        #expect(!root.path.hasPrefix(realRoot.path))
    }

    @Test
    func theOfflineAreaLivesInsideThatRoot() throws {
        let offline = try #require(OfflineCache.root())
        let root = try #require(StorageRoot.applicationSupport())
        #expect(offline.path.hasPrefix(root.path))
    }

    @Test
    func aProtectedCacheDirectoryLivesInsideThatRoot() throws {
        let directory = try #require(ProtectedCacheDirectory(name: "storage-root-test", fileExtension: "bin"))
        let root = try #require(StorageRoot.applicationSupport())
        #expect(directory.url.path.hasPrefix(root.path))
        try? FileManager.default.removeItem(at: directory.url)
    }
}
