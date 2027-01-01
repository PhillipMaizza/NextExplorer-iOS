import SwiftUI

public extension Color {
    /// Top leading stop of `LinearGradient.backgroundPrimary`: near `backgroundPrimary`
    /// with a faint accent tint.
    static let backgroundGradientTop = Color("BackgroundGradientTop", bundle: .module)
    /// Bottom trailing stop of `LinearGradient.backgroundPrimary`: same tint, pushed further
    /// toward `accent` for a subtle warm glow.
    static let backgroundGradientBottom = Color("BackgroundGradientBottom", bundle: .module)
}

public extension LinearGradient {
    /// The app's default screen background: a subtle top leading to bottom trailing wash
    /// from `backgroundPrimary` toward an accent tinted glow. Use in place of a flat
    /// `Color.backgroundPrimary` fill on full screen containers.
    static let backgroundPrimary = LinearGradient(
        colors: [.backgroundGradientTop, .backgroundGradientBottom],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// The accent color into a lighter tint of itself: for accent surfaces/borders that want
    /// a little depth instead of a flat `Color.accent` fill.
    static let accent = LinearGradient(
        colors: [.accent, .accent.mix(with: .white, by: 0.3)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

public enum ScreenBottomEdge {
    case plain, faded
}

public extension View {
    /// Fills the view with `LinearGradient.backgroundPrimary`, ignoring safe area edges
    /// like a screen background normally would.
    func backgroundGradient(bottomEdge: ScreenBottomEdge = .plain) -> some View {
        #if os(macOS)
            // Each screen paints its own card surface: a navigation stack keeps the screens below
            // the one on show alive, and a see through screen would show them.
            background(Color.regularCard.ignoresSafeArea())
        #else
            modifier(ScreenBackground(bottomEdge: bottomEdge))
        #endif
    }
}

#if os(iOS)
    private struct ScreenBackground: ViewModifier {
        let bottomEdge: ScreenBottomEdge
        @Environment(\.usesMacPalette) private var usesMacPalette

        func body(content: Content) -> some View {
            if usesMacPalette {
                content.background(Color.regularCard.ignoresSafeArea())
            } else {
                content
                    .background(LinearGradient.backgroundPrimary.ignoresSafeArea())
                    .overlay(alignment: .bottom) {
                        if bottomEdge == .faded {
                            fade
                        }
                    }
            }
        }

        private var fade: some View {
            LinearGradient(
                stops: [
                    .init(color: .backgroundGradientBottom.opacity(0), location: 0),
                    .init(color: .backgroundGradientBottom, location: 0.5),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
            .frame(height: .space24)
            .allowsHitTesting(false)
        }
    }
#endif
