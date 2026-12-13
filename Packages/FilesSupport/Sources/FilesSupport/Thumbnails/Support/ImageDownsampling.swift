import DesignSystem
import Foundation
import ShareUploads
#if os(macOS)
    import NXTAppKit
#endif

public enum ImageDownsampling {
    public static func image(from data: Data, maxPixelDimension: CGFloat) -> PlatformImage? {
        ThumbnailRendering.image(from: data, maxPixel: maxPixelDimension).map { PlatformImage(cgImage: $0) }
    }

    public static func image(from url: URL, maxPixelDimension: CGFloat) -> PlatformImage? {
        ThumbnailRendering.image(at: url, maxPixel: maxPixelDimension).map { PlatformImage(cgImage: $0) }
    }
}
