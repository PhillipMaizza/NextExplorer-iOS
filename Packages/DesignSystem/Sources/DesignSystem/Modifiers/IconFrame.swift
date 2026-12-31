import SwiftUI

@MainActor
public extension Image {
    func iconFrame(_ side: CGFloat) -> some View {
        resizable()
            .scaledToFit()
            .glowsWhenRedacted()
        #if os(iOS)
            .regularSquare(side)
        #else
            .frame(width: side, height: side)
        #endif
    }
}

#Preview("Icon frames") {
    HStack(spacing: .space16) {
        IconKit.delete.iconFrame(.size12)
        IconKit.delete.iconFrame(.size16)
        IconKit.delete.iconFrame(.size24)
    }
    .padding(.space16)
}
