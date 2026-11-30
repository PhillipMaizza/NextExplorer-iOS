import SwiftUI

public extension Image {
    func iconFrame(_ side: CGFloat) -> some View {
        resizable()
            .scaledToFit()
            .frame(width: side, height: side)
    }
}

#Preview("Icon frames") {
    HStack(spacing: .space16) {
        IconKit.delete.iconFrame(.iconXSmall)
        IconKit.delete.iconFrame(.iconSmall)
        IconKit.delete.iconFrame(.iconMedium)
    }
    .padding(.space16)
}
