import CoreModels
import CryptoKit
@testable import FilesClient
import Foundation
import Testing
import TestUtils

@Suite("Account scoped preview and offline cache clearing")
struct AccountScopedPreviewCacheTests: AccountScopedCacheSupport {
    @Test("Preview cache: clearPreviewCache(scope:) removes only that account's slots in both namespaces")
    func previewClearScope() throws {
        let caches = makeRoot()
        defer { try? FileManager.default.removeItem(at: caches) }
        let item = FileItem(
            name: TestFile.aText,
            path: TestPath.docsLowercase,
            dateModified: fetchedAt,
            size: 1,
            kind: TestKind.text
        )
        var slotsByScope: [String: [URL]] = [:]
        for namespace in [FilesService.previewCacheNamespace, FilesService.rawDownloadCacheNamespace] {
            for scope in [accountA, accountB] {
                let slot = FilesService.previewCacheDirectory(for: item, namespace: namespace, scope: scope, in: caches)
                try FileManager.default.createDirectory(at: slot, withIntermediateDirectories: true)
                try Data("x".utf8).write(to: slot.appendingPathComponent("file.bin"))
                slotsByScope[scope, default: []].append(slot)
            }
        }

        FilesService.clearPreviewCache(scope: accountA, in: caches)

        for slot in slotsByScope[accountA] ?? [] {
            #expect(!FileManager.default.fileExists(atPath: slot.path))
        }
        for slot in slotsByScope[accountB] ?? [] {
            #expect(FileManager.default.fileExists(atPath: slot.path))
        }
        #expect(slotsByScope[accountA]?.count == 2)
    }

    @Test("Preview cache: previewCacheSizeBytes(scope:) counts only that account's slots and thumbnails")
    func previewSizeScope() throws {
        let caches = makeRoot()
        defer { try? FileManager.default.removeItem(at: caches) }
        let item = FileItem(
            name: TestFile.aText,
            path: TestPath.docsLowercase,
            dateModified: fetchedAt,
            size: 1,
            kind: TestKind.text
        )
        let thumbnails = caches.appendingPathComponent(FilesService.previewCacheRootDirectory, isDirectory: true)
            .appendingPathComponent(CacheLayout.thumbnailsDirectoryName, isDirectory: true)
        try FileManager.default.createDirectory(at: thumbnails, withIntermediateDirectories: true)
        for (scope, bytes) in [(accountA, "ab"), (accountB, "abcdefgh")] {
            for namespace in [FilesService.previewCacheNamespace, FilesService.rawDownloadCacheNamespace] {
                let slot = FilesService.previewCacheDirectory(for: item, namespace: namespace, scope: scope, in: caches)
                try FileManager.default.createDirectory(at: slot, withIntermediateDirectories: true)
                try Data(bytes.utf8).write(to: slot.appendingPathComponent("file.bin"))
            }
            try Data(bytes.utf8).write(to: thumbnails.appendingPathComponent(
                CacheAccountScope.scopedFileName("digest", scope: scope)
            ))
        }

        #expect(FilesService.previewCacheSizeBytes(scope: accountA, in: caches) == 6)
        #expect(FilesService.previewCacheSizeBytes(scope: accountB, in: caches) == 24)
    }

    @Test("Preview cache: an explicit scope decides the slot, not the process wide scope")
    func previewSlotFollowsTheCapturedScope() {
        let item = FileItem(
            name: TestFile.aText,
            path: TestPath.docsLowercase,
            dateModified: fetchedAt,
            size: 1,
            kind: TestKind.text
        )
        let slotA = FilesService.previewCacheDirectory(
            for: item,
            namespace: FilesService.previewCacheNamespace,
            scope: accountA
        )
        let slotB = FilesService.previewCacheDirectory(
            for: item,
            namespace: FilesService.previewCacheNamespace,
            scope: accountB
        )

        #expect(slotA != slotB)
        #expect(slotA.lastPathComponent.hasPrefix(CacheAccountScope.filePrefix(for: accountA) + "-"))
    }

    @Test("Offline cache: a slot is stored under the scope captured at start, not the current one")
    func offlineStoreUsesTheCapturedScope() throws {
        let scope = "offline-captured-\(TestID.name())"
        let item = FileItem(
            name: TestFile.aText,
            path: TestPath.docsLowercase,
            dateModified: fetchedAt,
            size: 1,
            kind: TestKind.text
        )
        defer { OfflineCache.removeScope(scope) }
        let downloaded = FileManager.default.temporaryDirectory.appendingPathComponent("offline-src-\(TestID.name())")
        try Data("x".utf8).write(to: downloaded)

        _ = try OfflineCache.store(downloadedURL: downloaded, item: item, scope: scope)

        #expect(OfflineCache.localURL(for: item, scope: scope) != nil)
        #expect(OfflineCache.localURL(for: item, scope: "\(scope)-other") == nil)
        #expect(OfflineCache.localURL(forPath: item.id, scope: scope) != nil)
    }

    @Test("Thumbnail caches: clearPreviewCache(scope:) removes only that account's thumbnail files")
    func thumbnailClearScope() throws {
        let caches = makeRoot()
        defer { try? FileManager.default.removeItem(at: caches) }
        let root = caches.appendingPathComponent(FilesService.previewCacheRootDirectory, isDirectory: true)
        var files: [URL] = []
        for directoryName in FilesService.flatScopedCacheSubdirectories {
            let directory = root.appendingPathComponent(directoryName, isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            for scope in [accountA, accountB] {
                let file = directory.appendingPathComponent(CacheAccountScope.scopedFileName("digest", scope: scope))
                try Data("x".utf8).write(to: file)
                files.append(file)
            }
        }

        FilesService.clearPreviewCache(scope: accountA, in: caches)

        let prefixA = CacheAccountScope.filePrefix(for: accountA)
        for file in files {
            #expect(FileManager.default.fileExists(atPath: file.path) == !file.lastPathComponent.hasPrefix(prefixA))
        }
    }

    @Test("Open With copies: clearPreviewCache(scope:) removes only that account's copies")
    func openWithClearScope() throws {
        let caches = makeRoot()
        defer { try? FileManager.default.removeItem(at: caches) }
        let directory = caches
            .appendingPathComponent(FilesService.previewCacheRootDirectory, isDirectory: true)
            .appendingPathComponent(CacheLayout.openWithDirectoryName, isDirectory: true)
        var copies: [String: URL] = [:]
        for scope in [accountA, accountB] {
            let folder = directory.appendingPathComponent(CacheAccountScope.scopedFileName("copy", scope: scope))
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data("x".utf8).write(to: folder.appendingPathComponent(SampleName.reportPDF))
            copies[scope] = folder
        }

        FilesService.clearPreviewCache(scope: accountA, in: caches)

        #expect(try !FileManager.default.fileExists(atPath: #require(copies[accountA]).path))
        #expect(try FileManager.default.fileExists(atPath: #require(copies[accountB]).path))
    }

    @Test("Offline files: removeScope deletes the named account's directory and keeps another's")
    func offlineRemoveScope() throws {
        let unique = TestID.name()
        let removed = "offline-test-removed-\(unique)"
        let kept = "offline-test-kept-\(unique)"
        func directory(for scope: String) throws -> URL {
            let rootURL = try #require(OfflineCache.root())
            let hex = SHA256.hash(data: Data(scope.utf8)).map { String(format: "%02x", $0) }.joined()
            return rootURL.appendingPathComponent(hex, isDirectory: true)
        }
        let removedDirectory = try directory(for: removed)
        let keptDirectory = try directory(for: kept)
        defer {
            try? FileManager.default.removeItem(at: removedDirectory)
            try? FileManager.default.removeItem(at: keptDirectory)
        }
        for url in [removedDirectory, keptDirectory] {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            try Data("x".utf8).write(to: url.appendingPathComponent("manifest.json"))
        }

        OfflineCache.removeScope(removed)

        #expect(!FileManager.default.fileExists(atPath: removedDirectory.path))
        #expect(FileManager.default.fileExists(atPath: keptDirectory.path))
    }
}
