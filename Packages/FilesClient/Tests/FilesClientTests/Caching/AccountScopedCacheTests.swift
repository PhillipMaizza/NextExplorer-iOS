import CoreModels
import CryptoKit
@testable import FilesClient
import Foundation
import Testing
import TestUtils

@Suite("Account scoped cache clearing")
struct AccountScopedCacheTests: AccountScopedCacheSupport {
    @Test("DirectoryCacheStore on disk: a bound store reports only its own account's size")
    func directoryBoundSize() {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = DirectoryCacheStore.onDisk(rootDirectory: root)
        store.bound(to: accountA).write(
            serverURL: serverURL,
            path: TestPath.docsLowercase,
            result: listing("a"),
            etag: nil,
            fetchedAt: fetchedAt
        )

        #expect(store.bound(to: accountA).totalSizeBytes() > 0)
        #expect(store.bound(to: accountB).totalSizeBytes() == 0)
    }

    @Test("DirectoryCacheStore on disk: clear(scope:) removes only that account's listings")
    func directoryClearScope() {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = DirectoryCacheStore.onDisk(rootDirectory: root)
        store.bound(to: accountA).write(
            serverURL: serverURL,
            path: TestPath.docsLowercase,
            result: listing("a"),
            etag: nil,
            fetchedAt: fetchedAt
        )
        store.bound(to: accountB).write(
            serverURL: serverURL,
            path: TestPath.docsLowercase,
            result: listing("b"),
            etag: nil,
            fetchedAt: fetchedAt
        )

        store.clear(scope: accountA)

        #expect(store.bound(to: accountA).read(serverURL: serverURL, path: TestPath.docsLowercase) == nil)
        #expect(store.bound(to: accountB).read(serverURL: serverURL, path: TestPath.docsLowercase)?.items
            .map(\.name) == ["b"])
    }

    @Test("DirectoryCacheStore on disk: clearing a scope with no entries is a no op")
    func directoryClearUnknownScope() {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = DirectoryCacheStore.onDisk(rootDirectory: root)
        store.bound(to: accountB).write(
            serverURL: serverURL,
            path: TestPath.docsLowercase,
            result: listing("b"),
            etag: nil,
            fetchedAt: fetchedAt
        )

        store.clear(scope: "unknown")
        store.clear(scope: "")

        #expect(store.bound(to: accountB).read(serverURL: serverURL, path: TestPath.docsLowercase) != nil)
    }

    @Test("DirectoryCacheStore on disk: a bound store writes its own scope regardless of the global scope")
    func directoryBoundWritesPinnedScope() {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = DirectoryCacheStore.onDisk(rootDirectory: root)
        let pinned = store.bound(to: accountA)

        pinned.write(
            serverURL: serverURL,
            path: TestPath.docsLowercase,
            result: listing("a"),
            etag: "\"v1\"",
            fetchedAt: fetchedAt
        )

        #expect(store.bound(to: accountA).read(serverURL: serverURL, path: TestPath.docsLowercase)?.etag == "\"v1\"")
        #expect(store.bound(to: accountB).read(serverURL: serverURL, path: TestPath.docsLowercase) == nil)
    }

    @Test("DirectoryCacheStore in memory: clear(scope:) keeps other accounts")
    func directoryInMemoryClearScope() {
        let store = DirectoryCacheStore.inMemory()
        store.bound(to: accountA).write(
            serverURL: serverURL,
            path: TestPath.docsLowercase,
            result: listing("a"),
            etag: nil,
            fetchedAt: fetchedAt
        )
        store.bound(to: accountB).write(
            serverURL: serverURL,
            path: TestPath.docsLowercase,
            result: listing("b"),
            etag: nil,
            fetchedAt: fetchedAt
        )

        store.clear(scope: accountA)

        #expect(store.bound(to: accountA).read(serverURL: serverURL, path: TestPath.docsLowercase) == nil)
        #expect(store.bound(to: accountB).read(serverURL: serverURL, path: TestPath.docsLowercase) != nil)
    }

    @Test("JSONCacheStore on disk: clear(scope:) removes only that account's payloads")
    func jsonClearScope() {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = JSONCacheStore.onDisk(rootDirectory: root)
        store.bound(to: accountA).write(key: TestCacheKey.favorites, data: Data("a".utf8))
        store.bound(to: accountA).write(key: "shares.byMe", data: Data("a2".utf8))
        store.bound(to: accountB).write(key: TestCacheKey.favorites, data: Data("b".utf8))

        store.clear(scope: accountA)

        #expect(store.bound(to: accountA).read(key: TestCacheKey.favorites) == nil)
        #expect(store.bound(to: accountA).read(key: "shares.byMe") == nil)
        #expect(store.bound(to: accountB).read(key: TestCacheKey.favorites)?.data == Data("b".utf8))
    }

    @Test("JSONCacheStore on disk: a bound store writes its own scope, not the one active at write time")
    func jsonBoundWritesPinnedScope() {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = JSONCacheStore.onDisk(rootDirectory: root)

        store.bound(to: accountA).write(key: TestCacheKey.favorites, data: Data("a".utf8))

        #expect(store.bound(to: accountA).read(key: TestCacheKey.favorites) != nil)
        #expect(store.bound(to: accountB).read(key: TestCacheKey.favorites) == nil)
    }

    @Test("JSONCacheStore on disk: a write queued just before clearAll never lands after it")
    func jsonClearAllWinsOverAQueuedWrite() {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = JSONCacheStore.onDisk(rootDirectory: root)

        store.bound(to: accountA).write(key: TestCacheKey.favorites, data: Data("a".utf8))
        store.clearAll()

        #expect(store.bound(to: accountA).read(key: TestCacheKey.favorites) == nil)
        #expect(store.totalSizeBytes() == 0)
    }

    @Test("JSONCacheStore in memory: clear(scope:) keeps other accounts")
    func jsonInMemoryClearScope() {
        let store = JSONCacheStore.inMemory()
        store.bound(to: accountA).write(key: TestCacheKey.favorites, data: Data("a".utf8))
        store.bound(to: accountB).write(key: TestCacheKey.favorites, data: Data("b".utf8))

        store.clear(scope: accountA)

        #expect(store.bound(to: accountA).read(key: TestCacheKey.favorites) == nil)
        #expect(store.bound(to: accountB).read(key: TestCacheKey.favorites) != nil)
    }

    @Test("clearAll still removes every scope")
    func clearAllRemovesEveryScope() {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = JSONCacheStore.onDisk(rootDirectory: root)
        store.bound(to: accountA).write(key: TestCacheKey.favorites, data: Data("a".utf8))
        store.bound(to: accountB).write(key: TestCacheKey.favorites, data: Data("b".utf8))

        store.clearAll()

        #expect(store.bound(to: accountA).read(key: TestCacheKey.favorites) == nil)
        #expect(store.bound(to: accountB).read(key: TestCacheKey.favorites) == nil)
    }
}
