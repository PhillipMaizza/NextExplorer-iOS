import SwiftUI

public struct DSBottomFade: View {
    private let color: Color

    public init(color: Color = .backgroundPrimary) {
        self.color = color
    }

    public var body: some View {
        LinearGradient(
            colors: [color.opacity(0), color],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(height: .space24)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

public extension View {
    func dsBottomBarBackground(isShown: Bool = true) -> some View {
        background {
            if isShown {
                VStack(spacing: .zero) {
                    DSBottomFade()
                    Color.backgroundPrimary
                }
                .padding(.top, -.space24)
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
            }
        }
    }
}

#Preview {
    Color.accent
        .overlay(alignment: .bottom) { DSBottomFade() }
        .frame(height: 120)
}
