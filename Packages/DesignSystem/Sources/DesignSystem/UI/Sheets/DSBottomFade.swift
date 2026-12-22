import SwiftUI

public struct DSBottomFade: View {
    public init() {}

    public var body: some View {
        LinearGradient(
            colors: [Color.backgroundPrimary.opacity(0), Color.backgroundPrimary],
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
