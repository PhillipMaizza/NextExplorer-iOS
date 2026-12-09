import DesignSystem
import SwiftUI

private enum Constants {
    static let glowEndFraction: CGFloat = 0.9
}

enum LoginPageGlow {
    case accent
    case none
}

extension EnvironmentValues {
    @Entry var loginPageGlow = LoginPageGlow.accent
}

/// A login page's own surface, the card colour. Each page carries one, so the outgoing page never
/// shows through mid slide.
struct LoginPageSurface: View {
    #if os(iOS)
        @Environment(\.horizontalSizeClass) private var horizontalSizeClass
        @Environment(\.loginPageGlow) private var glow
    #endif

    var body: some View {
        #if os(iOS)
            if horizontalSizeClass == .compact, glow == .accent {
                Color.regularCard
                    .overlay {
                        EllipticalGradient(
                            colors: [Color.accent.opacity(.opacityWash), Color.accent.opacity(.zero)],
                            center: .top,
                            endRadiusFraction: Constants.glowEndFraction
                        )
                    }
                    .ignoresSafeArea()
            } else {
                Color.regularCard
                    .ignoresSafeArea()
            }
        #else
            Color.regularCard
        #endif
    }
}

#Preview("Card") {
    LoginPageSurface()
        .frame(width: 320, height: 420)
        .regularCard()
        .padding(.space24)
        .regularChromeBackground()
}

#Preview("iPhone") {
    LoginPageSurface()
        .environment(\.horizontalSizeClass, .compact)
}
