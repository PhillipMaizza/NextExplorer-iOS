import AVFoundation
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import NetworkClient
import ShareUploads

struct ThumbnailRequest: Equatable {
    let serverURL: URL
    let path: String
    let signature: String
    let maxPixel: CGFloat
    let fileSize: Int64?
    let modified: Date?

    var cacheKey: String {
        DocumentThumbnailCache.cacheKey(id: path, signature: signature)
    }
}

struct ThumbnailLoader: Sendable {
    var states: @Sendable (ThumbnailRequest) -> AsyncStream<ThumbState>
    let loadDocumentPage: @MainActor @Sendable (
        _ entry: DocumentThumbnailStore.Entry, _ key: String, _ item: FileItem, _ serverURL: URL
    ) -> Void
    var serverLogo: @Sendable (_ url: URL) async -> Data?
    var decoded: @Sendable (_ data: Data, _ maxPixel: CGFloat) async -> PlatformImage?
    var localPicture: @Sendable (_ url: URL, _ kind: LocalThumbnailKind, _ maxPixel: CGFloat) async -> PlatformImage?
}

private enum Constants {
    static let pendingAttempts = 20
    static let frameTime = CMTime(seconds: 0, preferredTimescale: 60)
}

extension ThumbnailLoader: DependencyKey {
    static let liveValue = ThumbnailLoader(
        states: { request in
            AsyncStream { continuation in
                let task = Task {
                    await run(request) { continuation.yield($0) }
                    continuation.finish()
                }
                continuation.onTermination = { _ in task.cancel() }
            }
        },
        loadDocumentPage: { entry, key, item, serverURL in
            @Dependency(\.filesClient) var filesClient
            @Dependency(\.documentThumbnailCache) var documentThumbnailCache
            @Dependency(\.localThumbnailStore) var localThumbnailStore
            @Dependency(\.date) var date
            @Dependency(\.connectivity) var connectivity
            @Dependency(\.offlineFileStore) var offlineFileStore
            DocumentThumbnailStore.shared.load(
                entry: entry,
                key: key,
                item: item,
                services: .init(
                    serverURL: serverURL,
                    filesClient: filesClient,
                    cache: documentThumbnailCache,
                    localThumbnails: localThumbnailStore,
                    offlineFiles: offlineFileStore
                ),
                conditions: .init(now: date.now, isMetered: connectivity.isMetered())
            )
        },
        serverLogo: { url in
            @Dependency(\.networkClient) var networkClient
            guard
                let (data, response) = try? await networkClient.send(URLRequest(url: url)),
                HTTPStatus.success ~= response.statusCode
            else { return nil }
            return data
        },
        decoded: { data, maxPixel in await decode(data, maxPixel: maxPixel) },
        localPicture: { url, kind, maxPixel in
            switch kind {
            case .image: await downsampled(url, maxPixel: maxPixel)
            case .video: await firstFrame(of: url, maxPixelSize: maxPixel)
            case .document: await DocumentThumbnailCache.renderPage(of: url, maxPixel: maxPixel)
            }
        }
    )

    static let previewValue = ThumbnailLoader(
        states: { _ in AsyncStream { $0.yield(.empty)
            $0.finish()
        } },
        loadDocumentPage: { _, _, _, _ in },
        serverLogo: { _ in nil },
        decoded: { _, _ in nil },
        localPicture: { _, _, _ in nil }
    )

    static let testValue = previewValue

    private static func firstFrame(of url: URL, maxPixelSize: CGFloat) async -> PlatformImage? {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: maxPixelSize, height: maxPixelSize)
        guard let cgImage = try? await generator.image(at: Constants.frameTime).image else { return nil }
        return PlatformImage(cgImage: cgImage)
    }

    private static func downsampled(_ url: URL, maxPixel: CGFloat) async -> PlatformImage? {
        await Task.detached(priority: .userInitiated) {
            ImageDownsampling.image(from: url, maxPixelDimension: maxPixel)
        }.value
    }

    private static func decode(_ data: Data, maxPixel: CGFloat) async -> PlatformImage? {
        await Task.detached(priority: .utility) {
            ImageDownsampling.image(from: data, maxPixelDimension: maxPixel)
        }.value
    }

    private static func run(_ request: ThumbnailRequest, emit: (ThumbState) -> Void) async {
        @Dependency(\.thumbnailCache) var thumbnailCache
        @Dependency(\.offlineFileStore) var offlineFileStore
        @Dependency(\.localThumbnailStore) var localThumbnailStore
        let loader = ThumbnailContentLoader(
            serverURL: request.serverURL,
            path: request.path,
            signature: request.signature,
            maxPixel: request.maxPixel,
            thumbnailCache: thumbnailCache,
            offlineFileStore: offlineFileStore
        )
        if let own = await ownFileState(loader) {
            emit(own)
            return
        }
        let seeded = await seededImage(request, store: localThumbnailStore)
        if Task.isCancelled {
            return
        }
        if let seeded {
            emit(.image(seeded))
        }
        if seeded == nil, let local = await offlineImage(loader) {
            if !Task.isCancelled {
                emit(.image(local))
            }
            return
        }
        if let state = await serverState(request, loader: loader, seeded: seeded, store: localThumbnailStore) {
            emit(state)
        }
    }

    private static func ownFileState(_ loader: ThumbnailContentLoader) async -> ThumbState? {
        let item = loader.item
        if item.isAudio {
            return await ThumbState(image: loader.audioArtwork(), isFinal: !Task.isCancelled)
        }
        if TextSnippet.isTextKind(item.kind) {
            return await ThumbState(snippet: loader.textSnippet(), isFinal: !Task.isCancelled)
        }
        return nil
    }

    private static func serverState(
        _ request: ThumbnailRequest,
        loader: ThumbnailContentLoader,
        seeded: PlatformImage?,
        store: LocalThumbnailStore
    ) async -> ThumbState? {
        let dropSeedIfSeeded = {
            if seeded != nil {
                dropSeed(request.path, store: store)
            }
        }
        let thumbnailURL = await resolveThumbnailURL(request)
        if Task.isCancelled {
            return nil
        }
        guard let thumbnailURL else {
            return await ThumbState(image: loader.deviceDecodedImage(), isFinal: !Task.isCancelled)
        }
        if let cached = ThumbnailMemoryCache.shared.object(forKey: thumbnailURL as NSURL) {
            dropSeedIfSeeded()
            return .image(cached)
        }
        guard let data = try? await loader.thumbnailCache.data(thumbnailURL) else {
            return Task.isCancelled || seeded != nil ? nil : .empty
        }
        if Task.isCancelled {
            return nil
        }
        let decoded = await decode(data, maxPixel: request.maxPixel)
        if Task.isCancelled {
            return nil
        }
        if let decoded {
            remember(decoded, for: thumbnailURL)
            dropSeedIfSeeded()
        }
        return ThumbState(image: decoded ?? seeded, isFinal: true)
    }

    private static func resolveThumbnailURL(_ request: ThumbnailRequest) async -> URL? {
        @Dependency(\.filesClient) var filesClient
        @Dependency(\.thumbnailCache) var thumbnailCache
        @Dependency(\.continuousClock) var clock
        let serverURL = request.serverURL
        let path = request.path
        for _ in 0 ..< Constants.pendingAttempts {
            do {
                return try await thumbnailCache.resolvedURL(path, request.signature) {
                    try await filesClient.thumbnailURL(serverURL, path)
                }
            } catch let pending as ThumbnailPendingError {
                try? await clock.sleep(for: ThumbnailImage.pendingDelay(asked: pending.retryAfter))
                if Task.isCancelled {
                    return nil
                }
            } catch {
                return nil
            }
        }
        return nil
    }

    private static func seededImage(_ request: ThumbnailRequest, store: LocalThumbnailStore) async -> PlatformImage? {
        @Dependency(\.date) var date
        guard let fileSize = request.fileSize, let modified = request.modified else { return nil }
        return await SeededThumbnail.image(
            from: store,
            file: .init(path: request.path, size: fileSize, modified: modified),
            maxPixel: request.maxPixel, priority: .userInitiated, now: date.now
        )
    }

    private static func offlineImage(_ loader: ThumbnailContentLoader) async -> PlatformImage? {
        let target = loader.maxPixel
        let item = loader.item
        guard let local = await loader.keptCopy() else { return nil }
        let key = local.appendingPathComponent(String(Int(target))) as NSURL
        if let cached = ThumbnailMemoryCache.shared.object(forKey: key) {
            return cached
        }
        let image: PlatformImage? = if item.isVideo {
            await firstFrame(of: local, maxPixelSize: target)
        } else {
            await downsampled(local, maxPixel: target)
        }
        if let image {
            ThumbnailMemoryCache.shared.setObject(
                image, forKey: key, cost: ThumbnailMemoryCache.decodedByteCost(of: image)
            )
        }
        return image
    }

    private static func remember(_ image: PlatformImage, for url: URL) {
        ThumbnailMemoryCache.shared.setObject(
            image, forKey: url as NSURL, cost: ThumbnailMemoryCache.decodedByteCost(of: image)
        )
    }

    private static func dropSeed(_ path: String, store: LocalThumbnailStore) {
        Task.detached(priority: .utility) { store.remove(path) }
    }
}

extension DependencyValues {
    var thumbnailLoader: ThumbnailLoader {
        get { self[ThumbnailLoader.self] }
        set { self[ThumbnailLoader.self] = newValue }
    }
}
