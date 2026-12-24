import CoreModels
import DesignSystem
import SwiftUI

public struct FileTile: View {
    public init(
        item: FileItem,
        serverURL: URL? = nil,
        size: CGFloat = BrowseTableMetrics.tileSize,
        shouldShowPlayBadge: Bool = true,
        glyph: Image = IconKit.folderFill
    ) {
        self.item = item

        self.serverURL = serverURL

        self.size = size

        self.shouldShowPlayBadge = shouldShowPlayBadge
        self.glyph = glyph
    }

    let item: FileItem
    var serverURL: URL?
    var glyph = IconKit.folderFill
    var size: CGFloat = BrowseTableMetrics.tileSize
    var shouldShowPlayBadge = true

    private var radius: CGFloat {
        BrowseTableMetrics.tileRadius * size / BrowseTableMetrics.tileSize
    }

    private var hasPicture: Bool {
        !item.isDirectory && ThumbnailImage.canPicture(
            kind: item.kind,
            hasServerThumbnail: FileItem.isServerThumbnailKind(item.kind)
        )
    }

    public var body: some View {
        if let serverURL, hasPicture {
            ThumbnailImage(
                serverURL: serverURL,
                path: item.id,
                signature: item.cacheSignature,
                fallbackIcon: IconKit.document,
                fallbackKind: item.kind,
                iconTint: Color.secondaryDS,
                maxPixelDimension: BrowseTableMetrics.thumbnailMaxPixels,
                fileSize: item.size,
                modified: item.dateModified,
                fill: .crop
            )
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay {
                if item.isVideo, shouldShowPlayBadge {
                    IconKit.play
                        .resizable()
                        .scaledToFit()
                        .frame(
                            width: BrowseTableMetrics.playGlyphSize,
                            height: BrowseTableMetrics.playGlyphSize
                        )
                        .foregroundStyle(.white)
                        .shadow(radius: BrowseTableMetrics.playGlyphShadow)
                }
            }
        } else if let serverURL, DocumentThumbnailStore.isEligible(item) {
            DocumentThumbnailImage(serverURL: serverURL, item: item) {
                ItemTile(kind: item.kind, isDirectory: false, size: size)
            }
            .frame(width: size, height: size)
        } else {
            ItemTile(
                kind: item.kind,
                isDirectory: item.isDirectory,
                size: size,
                folderGlyph: glyph
            )
        }
    }
}

#Preview("File tiles") {
    HStack(spacing: .space16) {
        FileTile(item: FileItem(
            name: SampleName.projects,
            path: "",
            dateModified: .distantPast,
            size: 0,
            kind: FileItem.directoryKind
        ))
        FileTile(item: FileItem(name: "notes.pdf", path: "", dateModified: .distantPast, size: 0, kind: "pdf"))
    }
    .padding(.space16)
}
