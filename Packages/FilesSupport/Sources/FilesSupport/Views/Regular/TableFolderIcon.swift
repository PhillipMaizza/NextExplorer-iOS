import DesignSystem
import SwiftUI

public struct TableFolderIcon: View {
    public init(image: Image, tint: Color, isFilled: Bool = true, size: CGFloat = BrowseTableMetrics.iconSize) {
        self.image = image

        self.tint = tint

        self.isFilled = isFilled

        self.size = size
    }

    public let image: Image
    let tint: Color
    var isFilled = true
    public var size: CGFloat = BrowseTableMetrics.iconSize

    public var body: some View {
        image
            .resizable()
            .scaledToFit()
            .symbolVariant(isFilled ? .fill : .none)
            .foregroundStyle(tint)
            .frame(width: size, height: size)
    }
}

#Preview {
    HStack(spacing: .space16) {
        TableFolderIcon(image: IconKit.folderFill, tint: Color.accent)
        TableFolderIcon(image: IconKit.person, tint: Color.accent)
        TableFolderIcon(
            image: IconKit.availableOffline,
            tint: Color.accent,
            size: BrowseTableMetrics.badgeSize
        )
    }
    .padding(.space16)
}
