import SwiftUI

@MainActor
public extension Image {
    func iconFrame(_ side: CGFloat) -> some View {
        resizable()
            .scaledToFit()
        #if os(iOS)
            .regularSquare(side)
        #else
            .frame(width: side, height: side)
        #endif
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
