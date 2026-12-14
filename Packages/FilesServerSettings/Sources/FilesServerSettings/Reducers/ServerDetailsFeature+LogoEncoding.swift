import CoreModels
import DesignSystem
import Foundation
#if os(macOS)
    import NXTAppKit
#endif
#if os(iOS)
    import UIKit
#endif

public struct PickedLogoImage: @unchecked Sendable, Equatable {
    let image: PlatformImage

    public init(_ image: PlatformImage) {
        self.image = image
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.image === rhs.image
    }
}

extension ServerDetailsFeature {
    static let logoMaxPixelSize: CGFloat = 512
    static let logoJPEGQuality: CGFloat = 0.85

    nonisolated static func prepareLogo(_ image: PlatformImage) -> Data? {
        let longestEdge = max(image.size.width, image.size.height)
        let scale = longestEdge > logoMaxPixelSize ? logoMaxPixelSize / longestEdge : 1
        let targetSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)

        #if os(macOS)
            guard let cgImage = image.cgImage,
                  let resized = PlatformImageRenderer.image(size: targetSize, opaque: false, { context in
                      context.interpolationQuality = .high
                      context.draw(cgImage, in: CGRect(origin: .zero, size: targetSize))
                  })
            else { return nil }
        #else
            let format = UIGraphicsImageRendererFormat.default()
            format.scale = 1
            let resized = UIGraphicsImageRenderer(size: targetSize, format: format).image { _ in
                image.draw(in: CGRect(origin: .zero, size: targetSize))
            }
        #endif
        guard let encoded = resized.jpegData(compressionQuality: logoJPEGQuality),
              encoded.count <= maxLogoBytes else { return nil }
        return encoded
    }
}
