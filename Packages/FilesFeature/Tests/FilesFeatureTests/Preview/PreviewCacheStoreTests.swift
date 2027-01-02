import FilesClient
@testable import FilesFeature
@testable import FilesSupport
import Foundation
import Testing
import TestUtils

/// Exercises the live `PreviewCacheStore` on real files: the whole point is verifying actual on disk behavior.
struct PreviewCacheStoreTests {
    private let caches: URL
    private let store: PreviewCacheStore

    init() throws {
        caches = try temporaryFolder()
        store = .live(in: caches)
    }

    private var cacheDirectory: URL {
        caches.appendingPathComponent(CacheLayout.previewCacheName, isDirectory: true)
    }

    private func writeFile(named name: String, contents: String, in subdirectory: String) throws -> URL {
        let directory = cacheDirectory.appendingPathComponent(subdirectory, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let fileURL = directory.appendingPathComponent(name)
        try contents.write(to: fileURL, atomically: true, encoding: .utf8)
        return fileURL
    }

    // MARK: Happy path

    @Test
    func sizeCountsOnlyTheAccountsOwnSlots() throws {
        defer { try? FileManager.default.removeItem(at: caches) }
        func slot(_ namespace: String, _ scope: String) -> String {
            "\(namespace)/\(CacheAccountScope.scopedFileName("slot", scope: scope))"
        }

        _ = try writeFile(
            named: TestFile.aText,
            contents: TestValue.shortCode,
            in: slot(CacheLayout.previewNamespaceName, TestAccountID.alice)
        )
        _ = try writeFile(
            named: TestFile.bText,
            contents: "1234567890",
            in: slot(CacheLayout.rawDownloadNamespaceName, TestAccountID.alice)
        )
        _ = try writeFile(
            named: TestFile.aText,
            contents: "123",
            in: slot(CacheLayout.previewNamespaceName, TestAccountID.bob)
        )

        #expect(store.size(TestAccountID.alice) == 15)
        #expect(store.size(TestAccountID.bob) == 3)
    }

    @Test
    func clearRemovesTheWholeCacheDirectory() throws {
        defer { try? FileManager.default.removeItem(at: caches) }
        _ = try writeFile(named: TestFile.aText, contents: TestValue.hello, in: "preview/one")

        try store.clear()

        #expect(!FileManager.default.fileExists(atPath: cacheDirectory.path))
        #expect(store.size(TestAccountID.alice) == 0)
    }

    // MARK: Edge cases

    @Test
    func clearIsANoOpWhenTheCacheDirectoryDoesNotExist() throws {
        defer { try? FileManager.default.removeItem(at: caches) }

        try store.clear()
        try store.clear()

        #expect(!FileManager.default.fileExists(atPath: cacheDirectory.path))
    }
}
