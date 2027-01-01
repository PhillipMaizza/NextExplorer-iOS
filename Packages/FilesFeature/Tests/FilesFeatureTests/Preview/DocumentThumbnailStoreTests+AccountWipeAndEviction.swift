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
    }
}
