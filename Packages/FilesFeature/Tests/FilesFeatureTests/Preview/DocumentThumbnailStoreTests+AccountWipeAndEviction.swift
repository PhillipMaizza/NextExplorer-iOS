import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
@testable import FilesFeature
@testable import FilesSupport
import Foundation
import ShareUploads
import Testing
import TestUtils

extension DocumentThumbnailStoreTests {
    @Test
    func aLoadWhoseAccountIsWipedWhileItFetchesDrawsNothing() async {
        let store = DocumentThumbnailStore()
        let scope = TestID.name()
        let draws = LockIsolated(0)
        var client = FilesClient.previewValue
        client.downloadRawFileLowPriority = { _, _ in
            CacheAccountScope.markWiped(scope)
            return URL(fileURLWithPath: "/")
        }
        let cache = DocumentThumbnailCache { _, _, _ in
            draws.withValue { $0 += 1 }
            return nil
        }
        let file = item(size: 5, kind: TestKind.word)

        let (entry, task) = CacheAccountScope.withPinned(scope) {
            load(
                store, key: DocumentThumbnailCache.cacheKey(id: file.id, signature: file.cacheSignature),
                item: file, client: client, cache: cache
            )
        }
        await task?.value

        #expect(draws.value == 0)
        if case .loading = entry.state {} else {
            Issue.record("Expected loading, got \(entry.state)")
        }
    }

    @Test
    func aLoadStartedForAnAccountNoLongerActiveFetchesAndDrawsNothing() async {
        let store = DocumentThumbnailStore()
        let fetches = LockIsolated(0)
        let draws = LockIsolated(0)
        var client = FilesClient.previewValue
        client.downloadRawFileLowPriority = { _, _ in
            fetches.withValue { $0 += 1 }
            return URL(fileURLWithPath: "/")
        }
        let cache = DocumentThumbnailCache { _, _, _ in
            draws.withValue { $0 += 1 }
            return nil
        }
        let file = item(size: 5, kind: TestKind.word)

        let (entry, task) = load(
            store, key: DocumentThumbnailCache.cacheKey(id: file.id, signature: file.cacheSignature),
            item: file, client: client, cache: cache, scope: TestID.name()
        )
        await task?.value

        #expect(fetches.value == 0)
        #expect(draws.value == 0)
        if case .loading = entry.state {} else {
            Issue.record("Expected loading, got \(entry.state)")
        }
    }

    @Test("Two accounts with the same document path each see their own first page")
    func pagesAreKeptPerAccount() async {
        let store = DocumentThumbnailStore()
        let file = item(size: 5, kind: TestKind.word)
        var client = FilesClient.previewValue
        client.downloadRawFileLowPriority = { _, _ in URL(fileURLWithPath: "/\(CacheAccountScope.current)") }
        let drawn = LockIsolated<[String?]>([])
        let cache = DocumentThumbnailCache { _, _, url in
            drawn.withValue { $0.append(url?.path) }
            return PlatformImage()
        }

        func page(for account: String) async -> PlatformImage? {
            let (entry, task) = CacheAccountScope.withPinned(account) {
                load(
                    store, key: DocumentThumbnailCache.cacheKey(id: file.id, signature: file.cacheSignature),
                    item: file, client: client, cache: cache
                )
            }
            await task?.value
            return readyImage(entry)
        }

        #expect(await page(for: TestAccountID.alice) != nil)
        #expect(await page(for: TestAccountID.bob) != nil)
        #expect(drawn.value == [TestAccountID.alice, TestAccountID.bob].map { URL(fileURLWithPath: "/\($0)").path })
    }

    @Test
    func removeAllForgetsEveryEntry() {
        let store = DocumentThumbnailStore()
        let first = store.entry(forKey: "a")
        store.removeAll()
        #expect(store.entry(forKey: "a") !== first)
    }

    @Test
    func entryForKeyReturnsAStableBoxAndEvictsOldestPastTheCap() {
        let store = DocumentThumbnailStore()
        let first = store.entry(forKey: "a")
        #expect(store.entry(forKey: "a") === first)

        let later = (0 ..< 1000).map { store.entry(forKey: "\($0)") }
        #expect(store.entry(forKey: "999") === later[999])
        #expect(store.entry(forKey: "a") !== first)
    }
}
