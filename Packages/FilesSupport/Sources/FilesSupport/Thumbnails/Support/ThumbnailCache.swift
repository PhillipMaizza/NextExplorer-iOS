import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import NetworkClient
import NXTFoundation

/// Disk backed cache for thumbnail image bytes, keyed by the thumbnail's own URL. Safe to key
/// on the URL alone (rather than the source file's `dateModified`/`size`, which aren't
/// available here) because the server itself bakes a content hash into that URL: see
/// `FilesService.thumbnailURL`'s doc comment: a changed file gets a *different* URL, so a
/// stale cache entry can't outlive the content it was fetched for. Lives under the same
/// `Library/Caches/PreviewCache` root `PreviewCacheStore` reports on/clears, so "Clear Cache"
/// in Settings covers thumbnails too.
public struct ThumbnailCache: Sendable {
    let data: @Sendable (_ url: URL) async throws -> Data
    /// Resolves and remembers a file's thumbnail URL, so reopening a folder doesn't rehit
    /// `GET /api/thumbnails/*` once per file. The server bakes the file's content hash into
    /// the URL it returns, so a remembered mapping is valid only while the file is unchanged:
    /// `signature` (`FileItem.cacheSignature`) keys that. `resolve` runs only on a cache miss
    /// or a changed signature. A `nil` result (the server says the file has none) is remembered
    /// for `emptyRecordLifetime`, so an unthumbnailable file isn't asked about again on every
    /// scroll yet a thumbnail made later is found. A throw (still being made, offline, a failed
    /// request) is passed on and remembers nothing.
    let resolvedURL: @Sendable (
        _ path: String, _ signature: String, _ resolve: @Sendable () async throws -> URL?
    ) async throws -> URL?
    /// Empties the process wide in memory decoded thumbnail cache. Called at every session
    /// boundary (sign out, session expiry, fresh sign in) and from "Clear Cache" so no decoded
    /// image survives an account switch. The on disk bytes live under the preview cache root and
    /// are cleared separately by `PreviewCacheStore`.
    public var clearMemory: @Sendable () -> Void

    public init(
        data: @escaping @Sendable (_ url: URL) async throws -> Data,
        resolvedURL: @escaping @Sendable (
            _ path: String, _ signature: String, _ resolve: @Sendable () async throws -> URL?
        ) async throws -> URL?,
        clearMemory: @escaping @Sendable () -> Void
    ) {
        self.data = data
        self.resolvedURL = resolvedURL
        self.clearMemory = clearMemory
    }
}

extension ThumbnailCache: DependencyKey {
    private static func previewCacheDirectory() throws -> URL {
        try FileManager.default.url(
            for: .cachesDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        .appendingPathComponent(CacheLayout.previewCacheName, isDirectory: true)
    }

    private static func cacheFileURL(for url: URL, in directory: URL) -> URL {
        directory.appendingPathComponent(CacheLayout.thumbnailsDirectoryName, isDirectory: true)
            .appendingPathComponent(CacheAccountScope.scopedFileName(url.absoluteString.sha256Hex()))
    }

    private static func resolutionRecordURL(for path: String, in directory: URL) -> URL {
        directory.appendingPathComponent(CacheLayout.thumbnailURLsDirectoryName, isDirectory: true)
            .appendingPathComponent(CacheAccountScope.scopedFileName(path.sha256Hex()))
    }

    private static let resolutionRecordSeparator = "\u{0}"
    /// How long "this file has no thumbnail" is believed. Older releases wrote that verdict for a
    /// thumbnail the server had only not made yet, so it is checked again after this.
    static let emptyRecordLifetime: TimeInterval = .hour

    public static var liveValue: ThumbnailCache {
        @Dependency(\.networkClient) var networkClient
        return live(networkClient: networkClient)
    }

    private static func load(_ url: URL, into fileURL: URL, networkClient: NetworkClient) async throws -> Data {
        if let cached = try? Data(contentsOf: fileURL) {
            return cached
        }
        let scope = CacheAccountScope.current
        let wipeStamp = CacheAccountScope.wipeStamp(scope)
        // Stream to a temp file rather than buffering. `thumbnailURL` can fall back to a
        // full size preview, so accumulating the response in memory (worse, byte by byte)
        // burned seconds of CPU and stalled the UI. `NetworkClient`'s download session
        // streams to disk, cancels cleanly when the owning view's `.task` is torn down, keeps
        // no HTTP cache and presents the server's client certificate (mTLS). Not the low
        // priority session: its two connection cap would fill a grid two at a time.
        let (downloadedURL, httpResponse) = try await networkClient.download(URLRequest(url: url))
        defer { try? FileManager.default.removeItem(at: downloadedURL) }
        guard HTTPStatus.success ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
        let downloadedSize = (try? downloadedURL.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        // Hard ceiling on a single thumbnail response. `thumbnailURL` can fall back to
        // `GET /api/preview?path=...`, i.e. a full size original, and a hostile or misconfigured
        // server can point it anywhere, so an uncapped buffer here is an OOM vector per grid cell.
        guard downloadedSize <= NetworkClient.defaultMaxInMemoryResponseBytes else {
            throw URLError(.dataLengthExceedsMaximum)
        }
        guard !Task.isCancelled, CacheAccountScope.wipeStamp(scope) == wipeStamp else {
            return try Data(contentsOf: downloadedURL)
        }
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        fileURL.removeQuietly()
        try FileManager.default.moveItem(at: downloadedURL, to: fileURL)
        CacheTrimSchedule.shared.recordWriteAndTrimIfDue()
        return try Data(contentsOf: fileURL)
    }

    private static func resolution(
        _ path: String,
        signature: String,
        in directory: URL?,
        resolve: () async throws -> URL?
    ) async throws -> URL? {
        let recordURL = directory.map { resolutionRecordURL(for: path, in: $0) }
        if let recordURL,
           let record = try? String(contentsOf: recordURL, encoding: .utf8)
        {
            let parts = record.components(separatedBy: resolutionRecordSeparator)
            if parts.count == 2, parts[0] == signature {
                if !parts[1].isEmpty {
                    return URL(string: parts[1])
                }
                let written = (try? recordURL.resourceValues(forKeys: [.contentModificationDateKey]))?
                    .contentModificationDate ?? .distantPast
                if Date().timeIntervalSince(written) < emptyRecordLifetime {
                    return nil
                }
            }
        }
        let scope = CacheAccountScope.current
        let wipeStamp = CacheAccountScope.wipeStamp(scope)
        let resolved = try await resolve()
        if let recordURL, !Task.isCancelled, CacheAccountScope.wipeStamp(scope) == wipeStamp {
            try? FileManager.default.createDirectory(
                at: recordURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try? "\(signature)\(resolutionRecordSeparator)\(resolved?.absoluteString ?? "")"
                .write(to: recordURL, atomically: true, encoding: .utf8)
        }
        return resolved
    }

    static func live(
        networkClient: NetworkClient,
        downloads: PreviewDownloadCoordinator<Data> = .init(whenAbandoned: .cancels),
        directory: @escaping @Sendable () throws -> URL = { try previewCacheDirectory() }
    ) -> ThumbnailCache {
        ThumbnailCache(
            data: { url in
                let fileURL = try cacheFileURL(for: url, in: directory())
                return try await downloads.run(forFileAt: fileURL) {
                    try await load(url, into: fileURL, networkClient: networkClient)
                }
            },
            resolvedURL: { path, signature, resolve in
                try await resolution(path, signature: signature, in: try? directory(), resolve: resolve)
            },
            clearMemory: { ThumbnailMemoryCache.removeAll() }
        )
    }

    public static let testValue = ThumbnailCache(
        data: { _ in throw Unimplemented() },
        resolvedURL: { _, _, resolve in try await resolve() },
        clearMemory: {}
    )

    private struct Unimplemented: Error {}
}

public extension DependencyValues {
    var thumbnailCache: ThumbnailCache {
        get { self[ThumbnailCache.self] }
        set { self[ThumbnailCache.self] = newValue }
    }
}
