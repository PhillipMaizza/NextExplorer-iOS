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
    static let playBadgeShadowRadius: CGFloat = .space2
    static let renderScale: CGFloat = 3
    static let hiddenOpacity: Double = 0
    static let shownOpacity: Double = 1
}

public enum LocalThumbnailKind: Sendable {
    case image
    case video
    case document
}

public struct LocalThumbnailView<Fallback: View>: View {
    private let url: URL
    private let size: CGFloat
    private let kind: LocalThumbnailKind
    private let fallback: Fallback

    public init(url: URL, size: CGFloat, kind: LocalThumbnailKind, @ViewBuilder fallback: () -> Fallback) {
        self.url = url
        self.size = size
        self.kind = kind
        self.fallback = fallback()
    }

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
            case let .loaded(frame) where kind == .document:
                DocumentPagePicture(image: frame)
            case let .loaded(frame):
                Image(platformImage: frame)
                    .resizable()
                    .scaledToFill()
            case .failed:
                fallback
            case .loading:
                ThumbnailLoadingPlaceholder()
            }
            if kind == .video {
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
            if let image = await thumbnailLoader.localPicture(url, kind, size * Constants.renderScale) {
                phase = .loaded(image)
            } else if !Task.isCancelled {
                // A cancelled generate (row scrolled away) is not a failure; leave the
                // placeholder so reappearing retries instead of dropping to the generic icon.
                phase = .failed
            }
        }
    }
}

#Preview("Nothing can draw it") {
    LocalThumbnailView(url: URL(fileURLWithPath: "/nonexistent/report.pdf"), size: .size40, kind: .document) {
        FileTypeIcon(kind: "pdf")
    }
    .padding(.space16)
}
