import AppStorageKeys
import DesignSystem
import Localization
import SwiftUI

private enum Constants {
    static let spacing: CGFloat = .size6
    static let wellRadius: CGFloat = .radiusMedium
    static let squareRatio: CGFloat = 1
    static let roomyRatio: CGFloat = 4.0 / 3.0
    static let overlayInset: CGFloat = .size6
    static let selectionSize: CGFloat = .size24
    static let selectionRingWidth: CGFloat = .borderWidthStrong
    static let openingDimOpacity: Double = .opacityDim
    static let emptyCircleOpacity = 0.85
    static let fullOpacity: Double = 1
    static let previewWidth: CGFloat = 120
    #if os(macOS)
        static let captionInset: CGFloat = .space4
    #elseif os(iOS)
        static let captionInset: CGFloat = .space4
    #endif
}

/// A file in the grid: a rounded picture well (the thumbnail, a page, or the kind chip for files with
/// nothing to show), then the name and its size. Select mode rings the well and shows the selection
/// circle in its corner.
struct FileGridTile<Picture: View>: View {
    let name: String
    let isHidden: Bool
    let sizeText: String?
    var isFavorite = false
    var isAvailableOffline = false
    var isOpening = false
    var matchedSource: PreviewMatchedSource?
    @ViewBuilder let picture: () -> Picture
    @Environment(\.gridTileSelection) private var selection
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isRegularLayout) private var isRegularLayout
    @AppStorage(AppStorageKeys.thumbnailSize) private var thumbnailSizeRaw = ThumbnailSize.medium.rawValue

    private var isRoomy: Bool {
        (ThumbnailSize(rawValue: thumbnailSizeRaw) ?? .medium).isRoomy
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Constants.spacing) {
            well
            // The name and its size read as one label, tighter than the gap under the well.
            VStack(alignment: .leading, spacing: 0) {
                GridTileName(
                    name: name,
                    type: isRoomy ? .body2(.semibold) : .body3(.semibold),
                    style: selection.nameStyle(isHidden: isHidden),
                    isFavorite: isFavorite,
                    isAvailableOffline: isAvailableOffline
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                caption
            }
            .padding(.horizontal, Constants.captionInset)
        }
        // The ring, the circle and the name's colour change in one step.
        .animation(DSMotion.selectModeStep, value: selection)
    }

    private var well: some View {
        let shape = RoundedRectangle(cornerRadius: Constants.wellRadius, style: .continuous)
        return Rectangle()
            .fill(colorScheme.surfaceFill(isRegular: isRegularLayout))
            .aspectRatio(isRoomy ? Constants.roomyRatio : Constants.squareRatio, contentMode: .fit)
            .overlay {
                picture()
                    .opacity(isHidden ? .opacityHalf : Constants.fullOpacity)
            }
            .overlay {
                if isOpening {
                    Color.black.opacity(Constants.openingDimOpacity)
                    DSSpinner()
                        .controlSize(.small)
                }
            }
            .clipShape(shape)
            .previewMatchedSource(matchedSource)
            .overlay(alignment: .topTrailing) {
                HStack(spacing: Constants.overlayInset) {
                    if selection != .off {
                        DSSelectionIndicator(isSelected: selection.isHighlighted, size: Constants.selectionSize)
                            .background {
                                Circle().fill(
                                    isRegularLayout
                                        ? Color.white.opacity(Constants.emptyCircleOpacity)
                                        : Color.backgroundPrimary
                                )
                            }
                            .overlay {
                                if isRegularLayout, !selection.isHighlighted {
                                    Circle().strokeBorder(
                                        Color.black.opacity(.opacityHalf),
                                        lineWidth: .borderWidthFocused
                                    )
                                }
                            }
                    }
                }
                .padding(Constants.overlayInset)
            }
            .overlay {
                shape.strokeBorder(Color.accent, lineWidth: Constants.selectionRingWidth)
                    .opacity(selection.isHighlighted ? Constants.fullOpacity : 0)
            }
            .dsTapFlashHighlight(cornerRadius: Constants.wellRadius)
    }

    private var caption: some View {
        Text(sizeText ?? "")
            .type(.caption(.regular), style: .secondary)
            .lineLimit(1)
    }
}

@MainActor
private func previewTile(
    _ name: String,
    kind: String = "pdf",
    isFavorite: Bool = false,
    isAvailableOffline: Bool = false,
    isOpening: Bool = false
) -> some View {
    FileGridTile(
        name: name,
        isHidden: name.hasPrefix("."),
        sizeText: "3.2 MB",
        isFavorite: isFavorite,
        isAvailableOffline: isAvailableOffline,
        isOpening: isOpening
    ) {
        FileKindChip(kind: kind)
    }
    .frame(width: Constants.previewWidth)
}

#Preview("States") {
    HStack(alignment: .top, spacing: .space12) {
        previewTile("Report.pdf")
        previewTile("Holiday.mov", kind: "mov", isFavorite: true, isAvailableOffline: true)
        previewTile("A very long file name that wraps over two lines.zip", kind: "zip")
    }
    .padding(.space16)
    .background(Color.backgroundPrimary)
}

#Preview("Hidden and opening, dark") {
    HStack(alignment: .top, spacing: .space12) {
        previewTile(".env", kind: "env")
        previewTile("Song.mp3", kind: "mp3", isOpening: true)
    }
    .padding(.space16)
    .background(Color.backgroundPrimary)
    .preferredColorScheme(.dark)
}

#Preview("Select mode") {
    HStack(alignment: .top, spacing: .space12) {
        previewTile("Notes.txt", kind: "txt")
        previewTile("setup.exe", kind: "exe")
            .dsGridTile(isSelecting: true, isSelected: false)
        previewTile("Budget.xlsx", kind: "xlsx", isFavorite: true)
            .dsGridTile(isSelecting: true, isSelected: true)
    }
    .padding(.space16)
    .background(Color.backgroundPrimary)
}
