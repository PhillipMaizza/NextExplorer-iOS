import SwiftUI

private struct ScrollStartOnResize: ViewModifier {
    @State private var width: CGFloat = .zero
    @Environment(\.layoutDirection) private var layoutDirection

    func body(content: Content) -> some View {
        content
            .id(layoutDirection == .rightToLeft ? width : .zero)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}

public extension View {
    func scrollStartOnResize() -> some View {
        modifier(ScrollStartOnResize())
    }
}

#Preview("Chips, right to left, narrow") {
    ScrollView(.horizontal, showsIndicators: false) {
        HStack {
            ForEach(1 ... 12, id: \.self) { index in
                Text(verbatim: "Chip \(index)")
                    .padding(.space8)
                    .background(Capsule().fill(Color.backgroundSecondary))
            }
        }
    }
    .scrollStartOnResize()
    .frame(width: 320)
    .environment(\.layoutDirection, .rightToLeft)
}
