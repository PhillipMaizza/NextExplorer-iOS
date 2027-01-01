import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Localization
import NetworkClient
import SampleData
import SwiftUI
#if os(macOS)
    import NXTAppKit
#endif

private enum Constants {
    /// Blur applied to the low quality thumbnail placeholder so its upscaling reads as a soft
    /// preview behind the sharpening image rather than a pixelated still.
    static let placeholderBlur: CGFloat = .size18
    /// The image settles from this scale to 1 when it finishes loading, for a subtle finish pop.
    static let settleFromScale: CGFloat = 1.03
}

extension EnvironmentValues {
    @Entry var galleryPhaseOverride: GalleryImagePhase?
}

public struct ImageGalleryPage: View {
    let item: FileItem
    let serverURL: URL
    /// When false (page is outside the retain window) the decoded bitmap is dropped so a large
    /// folder can't hold an image per page. Flips back true when swiped near, triggering a
    /// re decode.
    var isNear: Bool = true
    var onZoomChange: (Bool) -> Void = { _ in }

    @State private var store = Store(initialState: GalleryImageFeature.State()) { GalleryImageFeature() }

    @Environment(\.displayScale) private var displayScale
    @Environment(\.galleryPhaseOverride) private var phaseOverride
    #if os(macOS)
        @Environment(\.previewFallback) private var peekFallback
    #endif

    public init(
        item: FileItem,
        serverURL: URL,
        isNear: Bool = true,
        onZoomChange: @escaping (Bool) -> Void = { _ in }
    ) {
        self.item = item
        self.serverURL = serverURL
        self.isNear = isNear
        self.onZoomChange = onZoomChange
    }

    @ViewBuilder
    private func failure(_ message: String) -> some View {
        #if os(macOS)
            if peekFallback == nil {
                MacLoadFailedPage(item: item, message: message, onRetry: retry)
            } else {
                PreviewErrorView(message: message, onRetry: retry)
            }
        #elseif os(iOS)
            PreviewErrorView(message: message, onRetry: retry)
        #endif
    }

    private func retry() {
        store.send(.retryButtonTapped)
    }

    /// Decode ceiling for a still image. Generous enough that `ZoomableScrollView`'s 4x zoom
    /// still looks sharp, without ever holding a full 48MP bitmap resident. Sized off the
    /// window the app is in, which on iPhone Duo is whichever panel is showing.
    @MainActor private var maxPixelDimension: CGFloat {
        let bounds = PlatformScreen.bounds
        return Self.decodeTarget(screenLongSide: max(bounds.width, bounds.height), scale: displayScale)
    }

    /// The screen in pixels with 2x zoom room, capped. On a Mac a 5K screen asks for about 12000 px,
    /// a full resolution decode of almost any photo; the cap keeps one page's bitmap near 250 MB at
    /// most. On a phone or tablet the gallery keeps several pages decoded at once, so the cap is
    /// lower there to stay well clear of the memory limit.
    static func decodeTarget(screenLongSide: CGFloat, scale: CGFloat) -> CGFloat {
        min(screenLongSide * scale * zoomHeadroom, maxDecodePixelDimension)
    }

    /// Decoded past the screen so a zoomed in image stays sharp.
    static let zoomHeadroom = 2.0

    #if os(macOS)
        static let maxDecodePixelDimension: CGFloat = 8192
    #elseif os(iOS)
        static let maxDecodePixelDimension: CGFloat = 4096
    #endif

    /// The blurred thumbnail placeholder shows only before any frame has decoded, so a page never
    /// blanks to a spinner. Once even a rough streaming frame is up, it covers the placeholder.
    private var showsPlaceholder: Bool {
        guard item.supportsThumbnail else { return false }
        if case .loading = store.phase {
            return true
        }
        return false
    }

    private static func isShownAtPixelSize(_ image: PlatformImage) -> Bool {
        #if os(macOS)
            true
        #elseif os(iOS)
            ThumbnailImage.isIconSized(image)
        #endif
    }

    public var body: some View {
        ZStack {
            if showsPlaceholder {
                ThumbnailImage(
                    serverURL: serverURL,
                    path: item.id,
                    signature: item.cacheSignature,
                    fallbackIcon: IconKit.document,
                    iconTint: Color.secondaryDS,
                    fallbackSize: .zero,
                    fileSize: item.size,
                    modified: item.dateModified
                )
                .blur(radius: Constants.placeholderBlur)
                .clipped()
                .allowsHitTesting(false)
            }

            switch store.phase {
            case let .gif(url):
                // GIFs play their real animation via `AnimatedImageView`: a decoded still would
                // only ever show the first frame.
                ZoomableScrollView(onZoomChange: onZoomChange) {
                    AnimatedImageView(fileURL: url)
                        .accessibilityElement()
                        .accessibilityLabel(item.name)
                        .accessibilityAddTraits(.isImage)
                }
            case let .streaming(uiImage), let .loaded(uiImage):
                ZoomableScrollView(onZoomChange: onZoomChange) {
                    // A picture smaller than the space shows one point per pixel, as Quick Look does,
                    // instead of blown up; pinch still zooms it.
                    let iconSide = Self.isShownAtPixelSize(uiImage) ? uiImage.cgImage : nil
                    Image(platformImage: uiImage).resizable().scaledToFit()
                        .frame(
                            maxWidth: iconSide.map { CGFloat($0.width) },
                            maxHeight: iconSide.map { CGFloat($0.height) }
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .accessibilityLabel(item.name)
                }
                .transition(.opacity)
                .scaleEffect(store.phase.isFinal ? 1 : Constants.settleFromScale)
                .animation(DSMotion.galleryFade, value: store.phase.isFinal)
            case let .failed(message):
                failure(message)
            case .loading:
                DSSpinner()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(DSMotion.galleryFade, value: store.phase.hasImage)
        .task(id: "\(item.id)\u{0}\(item.cacheSignature)\u{0}\(isNear)\u{0}\(store.attempt)") {
            await store.send(.loadRequested(.init(
                item: item, serverURL: serverURL, isNear: isNear, target: maxPixelDimension,
                phaseOverride: phaseOverride
            ))).finish()
        }
        #if os(macOS)
        .modifier(PreviewZoomKeys())
        #endif
    }
}

#Preview("Photo") {
    ImageGalleryPage(
        item: FileItem(
            name: SampleName.vacationJPG,
            path: "",
            dateModified: .distantPast,
            size: 2_400_000,
            kind: "jpg"
        ),
        serverURL: SampleServer.url
    )
}

#Preview("Animated") {
    ImageGalleryPage(
        item: FileItem(name: "loop.gif", path: "", dateModified: .distantPast, size: 512_000, kind: "gif"),
        serverURL: SampleServer.url
    )
}

#Preview("Outside the window") {
    ImageGalleryPage(
        item: FileItem(
            name: SampleName.vacationJPG,
            path: "",
            dateModified: .distantPast,
            size: 2_400_000,
            kind: "jpg"
        ),
        serverURL: SampleServer.url,
        isNear: false
    )
}
