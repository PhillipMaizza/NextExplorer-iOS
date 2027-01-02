import CoreModels
import Foundation
import NetworkClient
import NXTFoundation

extension FilesService {
    private struct CacheSlot {
        let directory: URL
        let fileURL: URL
        let metaURL: URL
    }

    static let previewCacheRootDirectory = CacheLayout.previewCacheName
    static let rawPreviewFileExtension = "jpg"
    /// `previewCacheNamespace` / `rawDownloadCacheNamespace` keep `previewFile`
    /// (`GET /api/preview`) and `downloadRawFile` (`POST /api/download`) from ever sharing a
    /// cache entry for the same item: two different endpoints, nothing guarantees identical
    /// bytes for every kind that uses both (RAW images already diverge one direction).
    static let previewCacheNamespace = CacheLayout.previewNamespaceName
    static let rawDownloadCacheNamespace = CacheLayout.rawDownloadNamespaceName
    /// Flat subdirectories written by `FilesFeature` whose file names start with the account prefix
    /// (`CacheAccountScope.scopedFileName`): thumbnail bytes, remembered thumbnail URLs and
    /// rendered PDF first pages.
    static let flatScopedCacheSubdirectories = CacheLayout.flatScopedDirectories

    static let previewCacheMaxBytes: Int64 = .init(512 * ByteSize.mebibyte)

    /// The on disk cache slot for `item`'s downloaded preview: the directory, the file
    /// itself, and its staleness sidecar. RAW formats always come back as a JPEG stream
    /// (`rawPreviewService`) whatever the original extension, so they're stored with a
    /// matching name or QuickLook's extension based UTI detection tries to render JPEG bytes
    /// as e.g. `.nef` and fails.
    private func previewCacheSlot(for item: FileItem, scope: String) -> CacheSlot {
        let directory = Self.previewCacheDirectory(for: item, namespace: Self.previewCacheNamespace, scope: scope)
        let safeName = OfflineCache.dataFileName(item.name)
        let fileName = item.isRawImage ? "\(safeName).\(Self.rawPreviewFileExtension)" : safeName
        return CacheSlot(
            directory: directory,
            fileURL: directory.appendingPathComponent(fileName),
            metaURL: directory.appendingPathComponent(OfflineCache.metaSidecarName)
        )
    }

    /// The already downloaded preview file for `item`, or `nil` when it isn't cached (or the
    /// cache entry is stale). Pure disk check, no network.
    private func cachedPreviewFileURL(item: FileItem, scope: String) -> URL? {
        let slot = previewCacheSlot(for: item, scope: scope)
        guard FileManager.default.fileExists(atPath: slot.fileURL.path),
              let cachedMeta = try? String(contentsOf: slot.metaURL, encoding: .utf8),
              cachedMeta == item.cacheSignature
        else {
            return nil
        }
        Self.markUsed(slot)
        return slot.fileURL
    }

    func previewFile(serverURL: URL, item: FileItem) async throws -> URL {
        try await fetchPreviewFile(serverURL: serverURL, item: item, lowPriority: false)
    }

    /// `previewFile` served over the low priority session: for opportunistic fetches (PDF
    /// first page thumbnails) that must not compete with interactive traffic. Same cache
    /// slot, so a later tap to open reuses the download and a cache hit here returns with no
    /// network.
    func previewFileLowPriority(serverURL: URL, item: FileItem) async throws -> URL {
        try await fetchPreviewFile(serverURL: serverURL, item: item, lowPriority: true)
    }

    private func fetchPreviewFile(serverURL: URL, item: FileItem, lowPriority: Bool) async throws -> URL {
        // The scope is pinned here so a response that lands after an account switch is still written
        // to the account that asked for it.
        let scope = activeScope()
        // A durable offline pin wins over the ephemeral preview cache: it is the same file, never
        // evicted, and lets the preview open with no network at all.
        if let offline = OfflineCache.localURL(for: item, scope: scope) {
            return offline
        }
        if let cached = cachedPreviewFileURL(item: item, scope: scope) {
            return cached
        }
        guard let url = FilesClient.previewURL(serverURL: serverURL, item: item) else {
            throw FilesClientError.decoding("Could not build preview URL.")
        }
        let slot = previewCacheSlot(for: item, scope: scope)
        let request = Self.makeRequest(url: url, method: .get)
        do {
            return try await downloadToCache(request, slot: slot, item: item, scope: scope, lowPriority: lowPriority)
        } catch let error as FilesClientError where error == .offline {
            // Offline and the metadata checked pin missed (e.g. a Favorites direct open seeds a
            // placeholder `FileItem` with no real size/date): serve any pinned copy for this path as
            // a last resort rather than failing. Only when genuinely offline, never masking a real
            // server error or a changed file while online.
            if let fallback = OfflineCache.localURL(forPath: item.id, scope: scope) {
                return fallback
            }
            throw error
        }
    }

    /// `POST /api/download`, confirmed against `backend/src/routes/files/download.js` mounted
    /// at plain `/api` (not `/api/files`) in `backend/src/routes/index.js`: easy to get wrong
    /// by pattern matching the file's own path (`routes/files/download.js`) instead of its
    /// actual mount point.
    /// unlike `GET /api/preview`, this isn't restricted to `PREVIEWABLE_EXTENSIONS`: a single
    /// non directory target streams back as the raw file (`res.download`), whatever its kind.
    /// That's what makes client side archive browsing (`ZIPFoundation`/`Unrar.swift`) possible
    /// at all: the server has no listing only endpoint, so the whole archive has to come down
    /// first. Reuses `previewFile`'s cache layout (same staleness key) but under its own
    /// `namespace`, so the two endpoints never share a cache slot for the same item.
    func downloadRawFile(serverURL: URL, item: FileItem, lowPriority: Bool = false) async throws -> URL {
        let scope = activeScope()
        if let offline = OfflineCache.localURL(for: item, scope: scope) {
            return offline
        }
        let directory = Self.previewCacheDirectory(for: item, namespace: Self.rawDownloadCacheNamespace, scope: scope)
        let slot = CacheSlot(
            directory: directory,
            fileURL: directory.appendingPathComponent(OfflineCache.dataFileName(item.name)),
            metaURL: directory.appendingPathComponent(OfflineCache.metaSidecarName)
        )

        if FileManager.default.fileExists(atPath: slot.fileURL.path),
           let cachedMeta = try? String(contentsOf: slot.metaURL, encoding: .utf8),
           cachedMeta == item.cacheSignature
        {
            Self.markUsed(slot)
            return slot.fileURL
        }

        let url = serverURL.appendingPathComponent(APIPath.download)
        let request = try Self.jsonRequest(url: url, method: .post, body: DownloadRawFileBody(path: item.id))
        do {
            return try await downloadToCache(request, slot: slot, item: item, scope: scope, lowPriority: lowPriority)
        } catch let error as FilesClientError where error == .offline {
            if let fallback = OfflineCache.localURL(forPath: item.id, scope: scope) {
                return fallback
            }
            throw error
        }
    }

    /// Streams `item`'s verbatim bytes (`POST /api/download`) into the durable offline store so it
    /// opens with no network later. Returns the local file (a cache hit returns with no network).
    ///
    /// Deliberately NOT routed through `downloadCoordinator`: the coordinator runs its work in a
    /// detached task, which severs structured cancellation, so a cancelled offline run (a new download
    /// superseding an `autoSync`, or an explicit cancel) would leave the old transfer running and
    /// collide with the new one. Run directly instead, so cancelling the calling task propagates
    /// straight into `downloadWithProgress` and actually stops the transfer. The coordinator's only
    /// job was collapsing concurrent transfers into the same slot, which never happens here: a cache
    /// hit short circuits, and only one offline run is ever in flight (shared cancel id).
    func offlineDownloadFile(
        serverURL: URL,
        item: FileItem,
        onProgress: @Sendable @escaping (Double) -> Void = { _ in }
    ) async throws -> URL {
        let scope = activeScope()
        if let existing = OfflineCache.localURL(for: item, scope: scope) {
            return existing
        }
        guard OfflineCache.slot(for: item, create: true, scope: scope) != nil else {
            throw FilesClientError.decoding(OfflineCache.openFailureMessage)
        }
        let wipeStamp = CacheAccountScope.wipeStamp(scope)
        let url = serverURL.appendingPathComponent(APIPath.download)
        let request = try Self.jsonRequest(url: url, method: .post, body: DownloadRawFileBody(path: item.id))

        let downloadedURL: URL
        let response: HTTPURLResponse
        do {
            (downloadedURL, response) = try await networkClient.downloadWithProgress(request) { progress in
                if let fraction = progress.fraction {
                    onProgress(fraction)
                }
            }
        } catch {
            throw Self.mapTransportError(error)
        }
        defer { try? FileManager.default.removeItem(at: downloadedURL) }
        try Self.validate(response)
        guard scope == activeScope(), CacheAccountScope.wipeStamp(scope) == wipeStamp else {
            throw CancellationError()
        }
        do {
            return try OfflineCache.store(downloadedURL: downloadedURL, item: item, scope: scope)
        } catch let error as FilesClientError {
            throw error
        } catch {
            throw FilesClientError.decoding(error.localizedDescription)
        }
    }

    /// Deliberately bypasses the preview cache: a download the user keeps can be larger than the
    /// whole cache budget, and parking it there first only to copy it out doubled the disk cost and
    /// let eviction delete it before the copy. A pinned offline copy is reused with no network.
    func downloadItem(
        serverURL: URL,
        item: FileItem,
        onProgress: @Sendable @escaping (TransferProgress) -> Void
    ) async throws -> URL {
        if !item.isDirectory, let offline = OfflineCache.localURL(for: item, scope: activeScope()) {
            let copy = FileManager.default.temporaryDirectory
                .appendingPathComponent(NetworkClient.temporaryDownloadName())
            do {
                try FileManager.default.copyItem(at: offline, to: copy)
            } catch {
                throw FilesClientError.decoding(error.localizedDescription)
            }
            let size = copy.fileByteCount ?? 0
            onProgress(TransferProgress(receivedBytes: size, expectedBytes: size))
            return copy
        }
        return try await streamDownload(
            DownloadRawFileBody(path: item.id),
            serverURL: serverURL,
            onProgress: onProgress
        )
    }

    func downloadArchive(
        serverURL: URL,
        items: [FileItem],
        basePath: String,
        onProgress: @Sendable @escaping (TransferProgress) -> Void
    ) async throws -> URL {
        try await streamDownload(
            DownloadArchiveBody(items: items.map(\.id), basePath: basePath),
            serverURL: serverURL,
            onProgress: onProgress
        )
    }

    private func streamDownload(
        _ body: some Encodable,
        serverURL: URL,
        onProgress: @Sendable @escaping (TransferProgress) -> Void
    ) async throws -> URL {
        let url = serverURL.appendingPathComponent(APIPath.download)
        let request = try Self.jsonRequest(url: url, method: .post, body: body)
        return try await validatedDownload(request, onProgress: onProgress)
    }

    func validatedDownload(
        _ request: URLRequest,
        onProgress: @Sendable @escaping (TransferProgress) -> Void
    ) async throws -> URL {
        let downloadedURL: URL
        let response: HTTPURLResponse
        do {
            (downloadedURL, response) = try await networkClient.downloadWithProgress(request, onProgress)
        } catch {
            throw Self.mapTransportError(error)
        }
        do {
            try Self.validate(response)
        } catch {
            downloadedURL.removeQuietly()
            throw error
        }
        return downloadedURL
    }

    /// Streams `request`'s response to disk (never buffering it in memory: previews,
    /// downloads and whole archives can be very large) and lands it at `fileURL` with a
    /// staleness sidecar, or returns the existing cache entry untouched. Concurrent calls for
    /// the same `fileURL` share a single download via `downloadCoordinator`.
    private func downloadToCache(
        _ request: URLRequest, slot: CacheSlot, item: FileItem, scope: String, lowPriority: Bool = false
    ) async throws -> URL {
        let (directory, fileURL, metaURL) = (slot.directory, slot.fileURL, slot.metaURL)
        let networkClient = networkClient
        return try await downloadCoordinator.run(forFileAt: fileURL) {
            let wipeStamp = CacheAccountScope.wipeStamp(scope)
            let downloadedURL: URL
            let response: HTTPURLResponse
            do {
                (downloadedURL, response) = lowPriority
                    ? try await networkClient.lowPriorityDownload(request)
                    : try await networkClient.download(request)
            } catch {
                throw Self.mapTransportError(error)
            }
            defer { try? FileManager.default.removeItem(at: downloadedURL) }
            try Self.validate(response)
            // A shared transfer runs on past its callers' cancellation, so it checks for a wipe itself.
            if CacheAccountScope.wipeStamp(scope) != wipeStamp {
                throw CancellationError()
            }

            do {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                fileURL.removeQuietly()
                try FileManager.default.moveItem(at: downloadedURL, to: fileURL)
                try item.cacheSignature.write(to: metaURL, atomically: true, encoding: .utf8)
                Self.applyCacheProtection(to: fileURL)
                Self.applyCacheProtection(to: metaURL)
                Task.detached(priority: .utility) { Self.evictPreviewCacheIfNeeded(protecting: directory) }
                return fileURL
            } catch {
                throw FilesClientError.decoding(error.localizedDescription)
            }
        }
    }

    private static func markUsed(_ slot: CacheSlot) {
        try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: slot.metaURL.path)
    }

    /// Cached file bytes and directory listings are sensitive (they are the user's files).
    /// `.completeUnlessOpen` keeps them encrypted at rest while still allowing an in flight
    /// preview/download that opened the file before the device locked to finish.
    private static func applyCacheProtection(to url: URL) {
        FileProtection.apply(to: url)
    }
}
