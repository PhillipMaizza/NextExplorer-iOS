import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Synchronization
#if os(macOS)
    import NXTAppKit
#endif

enum ThumbnailMemoryCache {
    private static let shared: Mutex<NSCache<NSString, PlatformImage>> = {
        let cache = NSCache<NSString, PlatformImage>()
        cache.countLimit = 400
        cache.totalCostLimit = 96 * ByteSize.mebibyte
        return Mutex(cache)
    }()

    static func key(for url: URL, maxPixel: CGFloat, scope: String) -> String {
        CacheAccountScope.scopedFileName("\(url.absoluteString)#\(Int(maxPixel))", scope: scope)
    }

    static func image(for url: URL, maxPixel: CGFloat, scope: String) -> PlatformImage? {
        let key = key(for: url, maxPixel: maxPixel, scope: scope)
        return shared.withLock { $0.object(forKey: key as NSString) }
    }

    static func remember(_ image: PlatformImage, for url: URL, maxPixel: CGFloat, scope: String) {
        guard scope == CacheAccountScope.current else { return }
        let key = key(for: url, maxPixel: maxPixel, scope: scope)
        let cost = decodedByteCost(of: image)
        shared.withLock { $0.setObject(image, forKey: key as NSString, cost: cost) }
    }

    static func decodedByteCost(of image: PlatformImage) -> Int {
        guard let cgImage = image.cgImage else { return 0 }
        return cgImage.bytesPerRow * cgImage.height
    }

    static func removeAll() {
        shared.withLock { $0.removeAllObjects() }
        ThumbnailMisses.removeAll()
        TextSnippetCache.removeAll()
        Task { @MainActor in DocumentThumbnailStore.shared.removeAll() }
    }
}
