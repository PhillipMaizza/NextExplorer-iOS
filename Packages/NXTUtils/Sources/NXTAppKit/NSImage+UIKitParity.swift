#if os(macOS)
    import AppKit

    public extension NSImage {
        /// Mirrors `UIImage(cgImage:)`: a zero size makes AppKit use the bitmap's pixel size.
        convenience init(cgImage: CGImage) {
            self.init(cgImage: cgImage, size: .zero)
        }

        var cgImage: CGImage? {
            cgImage(forProposedRect: nil, context: nil, hints: nil)
        }

        func jpegData(compressionQuality: CGFloat) -> Data? {
            guard let cgImage else { return nil }
            return NSBitmapImageRep(cgImage: cgImage)
                .representation(using: .jpeg, properties: [.compressionFactor: compressionQuality])
        }

        /// AppKit decodes lazily per draw; drawing the bitmap once here front loads that cost.
        func preparingForDisplay() -> NSImage? {
            guard let cgImage, let context = CGContext(
                data: nil,
                width: cgImage.width,
                height: cgImage.height,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return nil }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: cgImage.width, height: cgImage.height))
            return context.makeImage().map { NSImage(cgImage: $0) }
        }
    }
#endif
