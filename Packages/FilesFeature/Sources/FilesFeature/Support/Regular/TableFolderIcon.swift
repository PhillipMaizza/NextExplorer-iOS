import DesignSystem
import SwiftUI

/// A tinted symbol sized for a table row's leading icon.
struct TableFolderIcon: View {
    let image: Image
    let tint: Color
    var isFilled = true
    var size: CGFloat = BrowseTableMetrics.iconSize

    var body: some View {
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
