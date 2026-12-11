import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation

extension TwoFactorFeature {
    private static let qrScale = CGFloat(8)

    nonisolated static func qrCodePNG(for text: String) -> Data? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: qrScale, y: qrScale)),
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CIContext().pngRepresentation(of: output, format: .RGBA8, colorSpace: colorSpace)
    }
}
