import CoreModels
import DesignSystem
import SwiftUI

private enum Constants {
    static let textPageInset: CGFloat = .space16
}

struct ThumbnailCell: View {
    let thumb: ThumbState
    let item: FileItem
    let fallbackIcon: Image
    var fallbackKind: String?
    let iconTint: Color
    var fallbackSize: CGFloat?
    var isGridWell = false
    var fill = ThumbnailFill.fit

    var body: some View {
        Group {
            if let snippet = thumb.snippet, isGridWell {
                TextThumbnailView(snippet: snippet)
                    .padding(Constants.textPageInset)
            } else if let snippet = thumb.snippet {
                TextThumbnailView(snippet: snippet)
            } else if let uiImage = thumb.image {
                if isGridWell, ThumbnailImage.isIconSized(uiImage) {
                    GridWellSymbol(kind: item.kind) { _ in
                        Image(platformImage: uiImage)
                            .resizable()
                            .scaledToFit()
                    }
                } else if isGridWell {
                    Image(platformImage: uiImage)
                        .resizable()
                        .scaledToFill()
                        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
                        .clipped()
                        .overlay(alignment: .bottomLeading) {
                            if item.isVideo || item.isAudio {
                                GridPlayBadge()
                            }
                        }
                } else {
                    ThumbnailPicture(image: uiImage, fill: fill)
                }
            } else if thumb.isEmpty || isGridWell || fallbackKind != nil {
                fallbackImage
            } else {
                ThumbnailLoadingPlaceholder()
            }
        }
    }

    private var fallbackImage: some View {
        Group {
            if isGridWell {
                FileKindChip(kind: item.kind)
            } else if let fallbackKind {
                FileTypeIcon(kind: fallbackKind)
            } else {
                fallbackIcon
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(iconTint)
            }
        }
        .frame(maxWidth: fallbackSize, maxHeight: fallbackSize)
    }
}

#Preview("Loading") {
    ThumbnailCell(
        thumb: .loading,
        item: ThumbnailContentLoader.item(path: "Photos/beach.jpg"),
        fallbackIcon: IconKit.document,
        iconTint: .secondaryDS
    )
    .frame(width: .iconMedium, height: .iconMedium)
    .padding(.space16)
}

#Preview("Empty") {
    ThumbnailCell(
        thumb: .empty,
        item: ThumbnailContentLoader.item(path: "Photos/beach.jpg"),
        fallbackIcon: IconKit.document,
        iconTint: .secondaryDS
    )
    .frame(width: .iconMedium, height: .iconMedium)
    .padding(.space16)
}
