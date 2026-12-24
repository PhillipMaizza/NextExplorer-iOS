import AVFoundation
import ComposableArchitecture
import DesignSystem
import SwiftUI
#if os(macOS)
    import NXTAppKit
#endif
#if os(iOS)
    import UIKit
#endif

private enum Constants {
    static let playBadgeFraction: CGFloat = 0.4
    static let playBadgeShadowRadius: CGFloat = 2
    static let renderScale: CGFloat = 3
    static let hiddenOpacity: Double = 0
    static let shownOpacity: Double = 1
    static let frameTime = CMTime(seconds: 0, preferredTimescale: 60)
}

public struct LocalThumbnailView: View {
    public init(url: URL, size: CGFloat, isVideo: Bool) {
        self.url = url
        self.size = size
        self.isVideo = isVideo
    }

    let url: URL
    let size: CGFloat
    let isVideo: Bool

    private enum FramePhase {
        case loading
        case loaded(PlatformImage)
        case failed
    }

    @State private var phase: FramePhase = .loading
    @Dependency(\.thumbnailLoader) private var thumbnailLoader

    private var frame: PlatformImage? {
        if case let .loaded(image) = phase {
            return image
        }
        return nil
    }

    public var body: some View {
        ZStack {
            switch phase {
            case let .loaded(frame):
                Image(platformImage: frame)
                    .resizable()
                    .scaledToFill()
            case .failed:
                FileTypeIcon(kind: url.pathExtension)
            case .loading:
                ThumbnailLoadingPlaceholder()
            }
            if isVideo {
                IconKit.playCircle
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(.white)
                    .frame(width: size * Constants.playBadgeFraction, height: size * Constants.playBadgeFraction)
                    .shadow(radius: Constants.playBadgeShadowRadius)
                    .opacity(frame == nil ? Constants.hiddenOpacity : Constants.shownOpacity)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: .radiusSmall))
        .task(id: url) {
            let load = isVideo ? thumbnailLoader.videoFrame : thumbnailLoader.localImage
            if let image = await load(url, size * Constants.renderScale) {
                phase = .loaded(image)
            } else if !Task.isCancelled {
                // A cancelled generate (row scrolled away) is not a failure; leave the
                // placeholder so reappearing retries instead of dropping to the generic icon.
                phase = .failed
            }
        }
    }

    static func firstFrame(of url: URL, maxPixelSize: CGFloat) async -> PlatformImage? {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: maxPixelSize, height: maxPixelSize)
        guard let cgImage = try? await generator.image(at: Constants.frameTime).image else { return nil }
        return PlatformImage(cgImage: cgImage)
    }
}
