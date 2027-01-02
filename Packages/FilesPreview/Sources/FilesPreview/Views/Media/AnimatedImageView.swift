import CoreModels
import DesignSystem
import FilesSupport
import ImageIO
import SwiftUI
#if os(macOS)
    import NXTAppKit
#endif

private enum Constants {
    /// Hard cap on how many frames are decoded, however many the file claims. Above this the
    /// source frames are sampled evenly and each kept frame's delay is scaled up to preserve
    /// the overall loop duration.
    static let maxFrameCount = 300
    /// Per frame ceiling before the decoded bytes budget tightens it further.
    static let maxFramePixelDimension: CGFloat = 1024
    /// Ceiling on the total decoded bitmap held for playback (~4 bytes/px). A backstop against
    /// a huge or deliberately crafted "GIF": a real animated GIF is far under this. Frames
    /// are downsampled so `frameCount * dimension^2 * 4` stays within it.
    static let maxDecodedBytes = 256 * ByteSize.mebibyte
    static let fallbackFrameDelay: Double = 0.1
    static let minFrameDelay: Double = 0.02
}

/// Frame decode shared by both platforms' players: downsampled, frame count capped and total
/// bitmap capped, so a crafted GIF can't exhaust memory.
enum AnimatedImageDecoder {
    struct Frames: @unchecked Sendable {
        let images: [CGImage]
        let duration: Double
    }

    static func decode(at url: URL) -> Frames? {
        // `CGImageSourceCreateWithURL` memory maps the file rather than reading it all into a
        // resident `Data` first.
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions) else { return nil }

        let sourceFrameCount = CGImageSourceGetCount(source)
        guard sourceFrameCount > 1 else {
            // Not actually animated: decode the single frame, still downsampled.
            return ImageDownsampling.image(from: url, maxPixelDimension: Constants.maxFramePixelDimension)?
                .cgImage
                .map { Frames(images: [$0], duration: 0) }
        }

        let frameCount = min(sourceFrameCount, Constants.maxFrameCount)
        let stride = max(1, sourceFrameCount / frameCount)
        let dimensionForBudget = (Double(Constants.maxDecodedBytes) / (Double(frameCount) * 4)).squareRoot()
        let maxPixelDimension = min(Constants.maxFramePixelDimension, CGFloat(dimensionForBudget))
        let thumbnailOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: max(1, maxPixelDimension),
        ]

        var frames: [CGImage] = []
        var totalDuration: Double = 0
        var sourceIndex = 0
        while sourceIndex < sourceFrameCount, frames.count < frameCount {
            if let cgImage = CGImageSourceCreateThumbnailAtIndex(
                source,
                sourceIndex,
                thumbnailOptions as CFDictionary
            ) {
                frames.append(cgImage)
                // Scale by `stride` so subsampling doesn't speed the loop up.
                totalDuration += frameDuration(source: source, index: sourceIndex) * Double(stride)
            }
            sourceIndex += stride
        }
        guard !frames.isEmpty else { return nil }
        let duration = totalDuration > 0 ? totalDuration : Double(frames.count) * Constants.fallbackFrameDelay
        return Frames(images: frames, duration: duration)
    }

    /// Mirrors how browsers/Apple's own GIF decoders read frame timing: prefer the
    /// unclamped delay, fall back to the clamped one, and treat anything under ~20ms as a
    /// (common, deliberately abused) authoring bug rather than a real near zero delay.
    private static func frameDuration(source: CGImageSource, index: Int) -> Double {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any],
              let gifProperties = properties[kCGImagePropertyGIFDictionary] as? [CFString: Any]
        else {
            return Constants.fallbackFrameDelay
        }
        let delay = (gifProperties[kCGImagePropertyGIFUnclampedDelayTime] as? Double)
            ?? (gifProperties[kCGImagePropertyGIFDelayTime] as? Double)
            ?? Constants.fallbackFrameDelay
        return delay < Constants.minFrameDelay ? Constants.fallbackFrameDelay : delay
    }
}

/// GIF player: decodes the capped frame set off the main actor, then steps through it on
/// the display timeline at the loop's uniform frame rate.
struct AnimatedImageView: View {
    let fileURL: URL

    @State private var frames: AnimatedImageDecoder.Frames?

    var body: some View {
        Group {
            if let frames, frames.images.count > 1 {
                // Ticks once per frame, not at the display's refresh rate.
                TimelineView(.animation(
                    minimumInterval: frames
                        .duration / Double(frames.images.count)
                )) { timeline in
                    frameImage(frames.images[frameIndex(at: timeline.date, in: frames)])
                }
            } else if let frame = frames?.images.first {
                frameImage(frame)
            } else {
                Color.clear
            }
        }
        .task(id: fileURL) {
            let url = fileURL
            let decoded = await Task.detached(priority: .userInitiated) {
                AnimatedImageDecoder.decode(at: url)
            }.value
            guard !Task.isCancelled else { return }
            frames = decoded
        }
    }

    private func frameImage(_ image: CGImage) -> some View {
        Image(decorative: image, scale: 1)
            .resizable()
            .scaledToFit()
    }

    private func frameIndex(at date: Date, in frames: AnimatedImageDecoder.Frames) -> Int {
        guard frames.duration > 0 else { return 0 }
        let elapsed = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: frames.duration)
        let progress = elapsed / frames.duration
        return min(frames.images.count - 1, Int(progress * Double(frames.images.count)))
    }
}

#if os(macOS)
    #Preview {
        AnimatedImageView(
            fileURL: URL(
                fileURLWithPath: "/System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/GenericDocumentIcon.icns"
            )
        )
        .previewCanvas(.dialog)
    }
#endif
