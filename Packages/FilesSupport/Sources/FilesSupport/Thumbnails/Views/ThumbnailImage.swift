import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import SampleData
import ShareUploads
import SwiftUI
#if os(macOS)
    import NXTAppKit
#endif
#if os(iOS)
    import UIKit
#endif

private enum Constants {
    /// The longest side, in pixels, of a picture drawn as an icon in a grid well (favicons run 16 to 128).
    static let iconSizedMaxPixels = 128
    static let squareTolerance: CGFloat = 0.1
    static let pendingRetryDelay = Duration.seconds(2)
    static let pendingMinDelay = Duration.milliseconds(500)
    static let pendingMaxDelay = Duration.seconds(10)
}

/// Lazily resolves and displays a thumbnail for one file: the typed icon when there is one (else
/// a small spinner) while the request is in flight, then either the image or `fallbackIcon`: on
/// failure or once resolved to no thumbnail (`GET /api/thumbnails/*` legitimately returns `{ thumbnail: "" }` for e.g.
/// PDFs
/// or when thumbnails are disabled server side). One request per instance: the API has no
/// bulk/listing variant, matching how the real web client also loads these per file.
///
/// Loads through `ThumbnailCache` rather than `AsyncImage(url:)` directly, so a thumbnail
/// already seen this session (or a prior one) is read from disk instead of rehitting the
/// server every time the row scrolls back into view.
public struct ThumbnailImage: View {
    public init(
        serverURL: URL,
        path: String,
        signature: String,
        fallbackIcon: Image,
        fallbackKind: String? = nil,
        iconTint: Color,
        fallbackSize: CGFloat? = nil,
        maxPixelDimension: CGFloat = 512,
        fileSize: Int64? = nil,
        modified: Date? = nil,
        isGridWell: Bool = false,
        fill: ThumbnailFill = .fit
    ) {
        self.serverURL = serverURL
        self.path = path
        self.signature = signature
        self.fallbackIcon = fallbackIcon
        self.fallbackKind = fallbackKind
        self.iconTint = iconTint
        self.fallbackSize = fallbackSize
        self.maxPixelDimension = maxPixelDimension
        self.fileSize = fileSize
        self.modified = modified
        self.isGridWell = isGridWell
        self.fill = fill
    }

    let serverURL: URL
    let path: String
    /// `FileItem.cacheSignature`: lets the resolved thumbnail URL be remembered on disk and
    /// rechecked only when the file itself changes.
    let signature: String
    let fallbackIcon: Image
    /// When set, a file with no thumbnail shows its typed page icon (like every other file row and
    /// tile) instead of the generic `fallbackIcon` glyph.
    var fallbackKind: String?
    let iconTint: Color
    /// The fallback's side when the image would fill a large frame (a video poster), so a missing
    /// thumbnail shows an icon at icon size rather than one stretched across the screen.
    var fallbackSize: CGFloat?
    /// Decode ceiling in pixels. A thumbnail is only ever shown at an icon/grid size, so
    /// decoding the server bytes (which can be a full size preview fallback) at full resolution
    /// is wasted memory and a main thread decode. Downsampled to this on a background task.
    var maxPixelDimension: CGFloat
    /// The file's size and modification date, when the caller has the file: a picture just
    /// shared into the app shows its seeded thumbnail (`LocalThumbnailStore`) until the server's
    /// own is in, but only if these say it is the file that was uploaded.
    var fileSize: Int64?
    var modified: Date?
    /// A grid tile's well: a picture covers it (cropped, a video frame with the play badge), first
    /// lines sit on a sheet, and a file with nothing to show takes the kind chip.
    var isGridWell = false
    var fill = ThumbnailFill.fit

    @State private var thumb = ThumbState.loading
    @State private var loadedKey: String?
    @Dependency(\.thumbnailLoader) private var thumbnailLoader

    /// How long to wait before asking again: what the server asked, kept within bounds so a wrong
    /// value from it can neither hammer it nor park the thumbnail for good.
    nonisolated static func pendingDelay(asked: Duration?) -> Duration {
        min(max(asked ?? Constants.pendingRetryDelay, Constants.pendingMinDelay), Constants.pendingMaxDelay)
    }

    nonisolated static func isSquare(_ image: PlatformImage) -> Bool {
        let size = image.size
        guard size.width > 0, size.height > 0 else { return false }
        return abs(size.width / size.height - 1) < Constants.squareTolerance
    }

    public nonisolated static func isIconSized(_ image: PlatformImage) -> Bool {
        guard let cgImage = image.cgImage else { return false }
        return max(cgImage.width, cgImage.height) <= Constants.iconSizedMaxPixels
    }

    /// Whether files of this kind are drawn from their own content, which the server makes no
    /// thumbnail of: an audio file's cover art and a text file's first lines.
    nonisolated static func shouldReadOwnContent(kind: String) -> Bool {
        FileItem.isAudioKind(kind) || TextSnippet.isTextKind(kind)
    }

    public nonisolated static func canPicture(kind: String?, hasServerThumbnail: Bool) -> Bool {
        hasServerThumbnail || kind.map(shouldReadOwnContent) == true
    }

    private var request: ThumbnailRequest {
        ThumbnailRequest(
            serverURL: serverURL, path: path, signature: signature, maxPixel: maxPixelDimension,
            fileSize: fileSize, modified: modified
        )
    }

    public var body: some View {
        ThumbnailCell(
            thumb: thumb,
            item: ThumbnailContentLoader.item(path: path),
            fallbackIcon: fallbackIcon,
            fallbackKind: fallbackKind,
            iconTint: iconTint,
            fallbackSize: fallbackSize,
            isGridWell: isGridWell,
            fill: fill
        )
        .task(id: request.cacheKey) {
            if loadedKey != request.cacheKey {
                loadedKey = request.cacheKey
                thumb = .loading
            }
            guard thumb.image == nil else { return }
            for await state in thumbnailLoader.states(request) {
                thumb = state
            }
        }
    }
}

#if DEBUG
    /// A small striped JPEG standing in for a seeded thumbnail in previews.
    private enum PreviewSeed {
        static let jpeg: Data? = {
            let side = 64
            guard let context = CGContext(
                data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            ) else { return nil }
            let colors = [
                CGColor(red: 0.94, green: 0.55, blue: 0.12, alpha: 1),
                CGColor(red: 0.12, green: 0.59, blue: 0.86, alpha: 1),
            ]
            for band in 0 ..< 8 {
                context.setFillColor(colors[band % colors.count])
                context.fill(CGRect(x: 0, y: band * side / 8, width: side, height: side / 8))
            }
            return context.makeImage().flatMap { ThumbnailRendering.jpegData($0, quality: 0.8) }
        }()
    }

    #Preview("Seeded from a file just shared into the app") {
        withDependencies {
            $0.thumbnailLoader.states = { _ in
                AsyncStream { continuation in
                    continuation.yield(
                        PreviewSeed.jpeg.flatMap { ImageDownsampling.image(
                            from: $0,
                            maxPixelDimension: 64
                        ) }
                        .map(ThumbState.image) ?? .empty
                    )
                    continuation.finish()
                }
            }
        } operation: {
            ThumbnailImage(
                serverURL: SampleServer.url,
                path: "Photos/beach.jpg",
                signature: "0|0",
                fallbackIcon: IconKit.document,
                iconTint: .secondaryDS,
                fileSize: 2048,
                modified: Date()
            )
            .frame(width: .size24, height: .size24)
            .padding(.space16)
        }
    }
#endif

#Preview("Falls back to icon (previewValue has no thumbnails)") {
    ThumbnailImage(
        serverURL: SampleServer.url,
        path: "Photos/vacation.jpg",
        signature: "0|0",
        fallbackIcon: IconKit.document,
        iconTint: .secondaryDS
    )
    .frame(width: .size24, height: .size24)
    .padding(.space16)
}
