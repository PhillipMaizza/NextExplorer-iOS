import SwiftUI

private enum Metrics {
    static let nameLines = 2
}

public enum ItemSheetTitle {
    case shortened
    case full

    fileprivate var lineLimit: Int? {
        switch self {
        case .shortened: Metrics.nameLines
        case .full: nil
        }
    }
}

public struct DSItemSheetHeader<Tile: View>: View {
    private let title: String
    private let titleLength: ItemSheetTitle
    private let subtitle: String?
    private let closeAccessibilityLabel: String
    private let onClose: (() -> Void)?
    private let tile: Tile

    public init(
        title: String,
        titleLength: ItemSheetTitle = .shortened,
        subtitle: String?,
        closeAccessibilityLabel: String,
        onClose: (() -> Void)?,
        @ViewBuilder tile: () -> Tile
    ) {
        self.title = title
        self.titleLength = titleLength
        self.subtitle = subtitle
        self.closeAccessibilityLabel = closeAccessibilityLabel
        self.onClose = onClose
        self.tile = tile()
    }

    public var body: some View {
        HStack(alignment: .top, spacing: .space12) {
            tile
            VStack(alignment: .leading, spacing: .space2) {
                Text(title)
                    .type(.body1(.semibold), style: .primaryOnSurface)
                    .lineLimit(titleLength.lineLimit)
                if let subtitle {
                    Text(subtitle)
                        .type(.body3(.regular), style: .secondary)
                        .lineLimit(1)
                }
            }
            .truncationMode(.middle)
            .frame(maxWidth: .infinity, minHeight: EmptyGuideTile.cardSize, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            if let onClose {
                DSCloseButton(accessibilityLabel: closeAccessibilityLabel, action: onClose)
            }
        }
    }
}

#Preview("Full title") {
    DSItemSheetHeader(
        title: "Contract signed by both parties after the second review round.pdf",
        titleLength: .full,
        subtitle: "Team Library / Contracts",
        closeAccessibilityLabel: "Close",
        onClose: {}
    ) {
        EmptyGuideTile(icon: IconKit.folderFill, size: EmptyGuideTile.cardSize)
    }
    .padding(.space24)
    .background(Color.backgroundPrimary)
}

#Preview("Shortened title") {
    DSItemSheetHeader(
        title: "Contract signed by both parties after the second review round.pdf",
        subtitle: "Team Library / Contracts",
        closeAccessibilityLabel: "Close",
        onClose: {}
    ) {
        EmptyGuideTile(icon: IconKit.folderFill, size: EmptyGuideTile.cardSize)
    }
    .padding(.space24)
    .background(Color.backgroundPrimary)
}
