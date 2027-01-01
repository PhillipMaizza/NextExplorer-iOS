import ComposableArchitecture
import DesignSystem
import FilesClient
@testable import FilesFeature
@testable import FilesSupport
import Foundation
import NetworkClient
import NXTFoundation
import Testing
import TestUtils

/// `ThumbnailCache.liveValue` hits the real filesystem for its cache layer; its network leg
/// (`URLSession.shared`) isn't mockable without a protocol seam. These tests exercise the
/// disk half: a pre-seeded byte cache entry is returned without a fetch, and `resolvedURL`
/// remembers a thumbnail-URL resolution across calls.
@Suite(.serialized, SerializedPreviewCacheAccess())
struct ThumbnailCacheTests {
    /// A `NetworkClient` with no endpoints: any network call these cache tests make is an issue.
    private let store = ThumbnailCache.live(networkClient: NetworkClient())

    private func cacheDirectory() throws -> URL {
        let cachesDirectory = try FileManager.default.url(
            for: .cachesDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        return cachesDirectory.appendingPathComponent("PreviewCache", isDirectory: true).appendingPathComponent(
            "thumbnails",
            isDirectory: true
        )
    }

    // MARK: Happy path

    @Test
    func dataReturnsThePreCachedBytesWithoutHittingTheNetwork() async throws {
        let url = URL(string: "\(TestHost.exampleURLString)/static/thumbnails/\(TestID.name()).webp")!
        let directory = try cacheDirectory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        // Same digest scheme `ThumbnailCache.liveValue` uses internally, so this pre-seeds
        // the exact cache slot `data(_:)` will look for.
        let key = CacheAccountScope.scopedFileName(url.absoluteString.sha256Hex())
        let fileURL = directory.appendingPathComponent(key)
        let expectedBytes = Data("fake-thumbnail-bytes".utf8)
        try expectedBytes.write(to: fileURL)
        defer { try? FileManager.default.removeItem(at: fileURL) }

        let data = try await store.data(url)

        #expect(data == expectedBytes)
    }

    // MARK: Edge cases

    @Test("A miss downloads through NetworkClient, so an mTLS server's thumbnails present the certificate")
    func missGoesThroughNetworkClient() async throws {
        let requested = LockIsolated<URL?>(nil)
        var network = NetworkClient()
        network.download = { request in
            requested.setValue(request.url)
            let file = FileManager.default.temporaryDirectory.appendingPathComponent("download-\(TestID.name())")
            try Data("thumb".utf8).write(to: file)
            return (file, HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }
        let url = URL(string: "\(TestHost.exampleURLString)/static/thumbnails/\(TestID.name()).webp")!

        let data = try await ThumbnailCache.live(networkClient: network).data(url)

        #expect(data == Data("thumb".utf8))
        #expect(requested.value == url)
    }

    @Test("Two views asking for the same missing thumbnail share one download")
    func sameMissDownloadsOnce() async throws {
        let joined = AsyncGate()
        let started = AsyncGate()
        let gate = AsyncGate()
        let downloads = LockIsolated(0)
        var network = NetworkClient()
        network.download = { request in
            downloads.withValue { $0 += 1 }
            started.open()
            try await gate.wait()
            let file = FileManager.default.temporaryDirectory.appendingPathComponent("download-\(TestID.name())")
            try Data("thumb".utf8).write(to: file)
            return (file, HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }
        let cache = ThumbnailCache.live(
            networkClient: network,
            downloads: PreviewDownloadCoordinator(whenAbandoned: .cancels, onJoin: { joined.open() })
        )
        let url = URL(string: "\(TestHost.exampleURLString)/static/thumbnails/\(TestID.name()).webp")!

        let first = Task { try await cache.data(url) }
        try await started.wait()
        let second = Task { try await cache.data(url) }
        try await joined.wait()
        gate.open()

        #expect(try await first.value == Data("thumb".utf8))
        #expect(try await second.value == Data("thumb".utf8))
        #expect(downloads.value == 1)
    }

    // MARK: resolvedURL (remembers the `GET /api/thumbnails` resolution across app launches)

    private func recordURL(forPath path: String) throws -> URL {
        let cachesDirectory = try FileManager.default.url(
            for: .cachesDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        return cachesDirectory
            .appendingPathComponent("PreviewCache", isDirectory: true)
            .appendingPathComponent("thumbnail-urls", isDirectory: true)
            .appendingPathComponent(CacheAccountScope.scopedFileName(path.sha256Hex()))
    }

    @Test
    func resolvedURLCallsTheResolverOnAMissAndRemembersTheResultForNextTime() async throws {
        let path = "Photos/\(TestID.name()).jpg"
        defer { try? FileManager.default.removeItem(at: try recordURL(forPath: path)) }
        let resolved = URL(string: "\(TestHost.exampleURLString)/static/thumbnails/abc.webp")!
        let callCount = LockIsolated(0)

        let first = try await store.resolvedURL(path, "100.0|4096") {
            callCount.withValue { $0 += 1 }
            return resolved
        }
        #expect(first == resolved)
        #expect(callCount.value == 1)

        // Same path + signature: served from the record, resolver never runs again.
        let second = try await store.resolvedURL(path, "100.0|4096") {
            callCount.withValue { $0 += 1 }
            return resolved
        }
        #expect(second == resolved)
        #expect(callCount.value == 1)
    }

    @Test
    func resolvedURLReResolvesWhenTheFileSignatureChanges() async throws {
        let path = "Photos/\(TestID.name()).jpg"
        defer { try? FileManager.default.removeItem(at: try recordURL(forPath: path)) }
        let old = URL(string: "\(TestHost.exampleURLString)/static/thumbnails/v1.webp")!
        let new = URL(string: "\(TestHost.exampleURLString)/static/thumbnails/v2.webp")!

        _ = try await store.resolvedURL(path, "1.0|10") { old }
        let afterEdit = try await store.resolvedURL(path, "2.0|20") { new }

        #expect(afterEdit == new)
    }

    @Test
    func resolvedURLRemembersANilResultSoAnUnthumbnailableFileIsNotReAsked() async throws {
        let path = "Docs/\(TestID.name()).pdf"
        defer { try? FileManager.default.removeItem(at: try recordURL(forPath: path)) }
        let callCount = LockIsolated(0)

        let first = try await store.resolvedURL(path, "5.0|1") {
            callCount.withValue { $0 += 1 }
            return nil
        }
        let second = try await store.resolvedURL(path, "5.0|1") {
            callCount.withValue { $0 += 1 }
            return nil
        }

        #expect(first == nil)
        #expect(second == nil)
        #expect(callCount.value == 1)
    }

    @Test
    func resolvedURLRemembersNothingWhenTheResolverThrowsSoAPendingThumbnailIsAskedAgain() async throws {
        let path = "Videos/\(TestID.name()).mp4"
        defer { try? FileManager.default.removeItem(at: try recordURL(forPath: path)) }
        let resolved = URL(string: "\(TestHost.exampleURLString)/static/thumbnails/frame.webp")!

        await #expect(throws: ThumbnailPendingError.self) {
            _ = try await store.resolvedURL(path, "7.0|9") { throw ThumbnailPendingError() }
        }
        let later = try await store.resolvedURL(path, "7.0|9") { resolved }

        #expect(later == resolved)
    }

    @Test
    func resolvedURLAsksAgainOnceAnEmptyRecordIsOlderThanItsLifetime() async throws {
        let path = "Videos/\(TestID.name()).mp4"
        defer { try? FileManager.default.removeItem(at: try recordURL(forPath: path)) }
        let resolved = URL(string: "\(TestHost.exampleURLString)/static/thumbnails/frame.webp")!

        _ = try await store.resolvedURL(path, "8.0|3") { nil }
        // The record an older release wrote for a thumbnail that was only not made yet.
        try FileManager.default.setAttributes(
            [.modificationDate: Date.distantPast],
            ofItemAtPath: recordURL(forPath: path).path
        )
        let later = try await store.resolvedURL(path, "8.0|3") { resolved }

        #expect(later == resolved)
    }

    // MARK: Session boundary

    @Test("Clearing memory at a session boundary drops decoded thumbnails, known misses and file text snippets")
    func clearMemoryEmptiesEveryInMemoryCache() throws {
        let url = try #require(URL(string: "\(TestHost.exampleURLString)/static/thumbnails/\(TestID.name()).webp"))
        let key = TestID.name()
        ThumbnailMemoryCache.remember(PlatformImage(), for: url, maxPixel: 64, scope: CacheAccountScope.current)
        ThumbnailMisses.insert(key)
        TextSnippetCache.remember(key, for: key)

        store.clearMemory()

        #expect(ThumbnailMemoryCache.image(for: url, maxPixel: 64, scope: CacheAccountScope.current) == nil)
        #expect(!ThumbnailMisses.contains(key))
        #expect(TextSnippetCache.snippet(for: key) == nil)
    }
}
