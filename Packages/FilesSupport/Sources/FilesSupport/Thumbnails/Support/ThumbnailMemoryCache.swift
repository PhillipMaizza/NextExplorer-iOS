import CoreModels
import DesignSystem
import FilesClient
import Foundation
#if os(macOS)
    import NXTAppKit
#endif

enum ThumbnailMemoryCache {
    private nonisolated(unsafe) static let shared: NSCache<NSString, PlatformImage> = {
        let cache = NSCache<NSString, PlatformImage>()
        cache.countLimit = 400
        cache.totalCostLimit = 96 * ByteSize.mebibyte
        return cache
    }()

    static func key(for url: URL, scope: String) -> String {
        CacheAccountScope.scopedFileName(url.absoluteString, scope: scope)
    }

    static func image(for url: URL, scope: String) -> PlatformImage? {
        shared.object(forKey: key(for: url, scope: scope) as NSString)
    }

    static func remember(_ image: PlatformImage, for url: URL, scope: String) {
        guard scope == CacheAccountScope.current else { return }
        shared.setObject(image, forKey: key(for: url, scope: scope) as NSString, cost: decodedByteCost(of: image))
    }

    static func decodedByteCost(of image: PlatformImage) -> Int {
        guard let cgImage = image.cgImage else { return 0 }
        return cgImage.bytesPerRow * cgImage.height
    }

    static func removeAll() {
        shared.removeAllObjects()
        ThumbnailMisses.removeAll()
        TextSnippetCache.removeAll()
        Task { @MainActor in DocumentThumbnailStore.shared.removeAll() }
    }
}
