import SwiftUI

public enum Elevation: CaseIterable {
    case lightOnly
    case card
    case bar
    case level1
    case notice
    case level4
    case level16
    case popover
    case panel
    case window

    fileprivate struct ShadowLayer {
        static let none = Self(opacity: 0, blur: 0)

        let opacity: Double
        let blur: CGFloat
        var y: CGFloat = 0
    }

    private enum Constants {
        static let restingEdge = 0.16
        static let restingShadow = 0.02
        static let floatingShadow = 0.12
        #if os(macOS)
            static let darkOpacity: Double = .opacityFaint
        #else
            static let darkOpacity = 0.25
        #endif
    }

    fileprivate func light(isHovered: Bool) -> (ShadowLayer, ShadowLayer) {
        switch self {
        case .lightOnly, .card, .level1:
            (
                ShadowLayer(
                    opacity: isHovered ? 2 * Constants.restingEdge : Constants.restingEdge,
                    blur: .borderWidthHairline
                ),
                ShadowLayer(opacity: Constants.restingShadow, blur: .space8, y: .space4)
            )
        case .bar, .notice, .level4, .level16, .popover, .panel, .window:
            (ShadowLayer(opacity: Constants.floatingShadow, blur: .space32, y: .space8), .none)
        }
    }

    fileprivate var dark: (ShadowLayer, ShadowLayer) {
        switch self {
        case .lightOnly: (.none, .none)
        case .card: (ShadowLayer(opacity: .opacityHover, blur: 3, y: 1), .none)
        case .bar: (ShadowLayer(opacity: .opacityHover, blur: 32), .none)
        case .level1: Self.stacked(ShadowLayer(opacity: Constants.darkOpacity, blur: 2), blur: 1, y: 1)
        case .notice: Self.stacked(ShadowLayer(opacity: .opacityFaint, blur: 2), blur: 6, y: 4)
        case .level4: Self.stacked(ShadowLayer(opacity: Constants.darkOpacity, blur: 2), blur: 6, y: 4)
        case .level16: Self.stacked(ShadowLayer(opacity: Constants.darkOpacity, blur: 24, y: 8), blur: 32, y: 16)
        case .popover: (ShadowLayer(opacity: 0.18, blur: 48, y: 8), .none)
        case .panel: (ShadowLayer(opacity: 0.35, blur: 60, y: 11), .none)
        case .window: (ShadowLayer(opacity: 0.35, blur: 90, y: 30), .none)
        }
    }

    private static func stacked(_ first: ShadowLayer, blur: CGFloat, y: CGFloat) -> (ShadowLayer, ShadowLayer) {
        (first, ShadowLayer(opacity: first.opacity, blur: blur, y: y))
    }
}

public extension View {
    func elevation(_ level: Elevation, isHovered: Bool = false) -> some View {
        modifier(ElevationModifier(level: level, isHovered: isHovered))
    }
}

private struct ElevationModifier: ViewModifier {
    let level: Elevation
    let isHovered: Bool
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let layers = colorScheme == .dark ? level.dark : level.light(isHovered: isHovered)
        return content
            .shadow(layers.0)
            .shadow(layers.1)
            .animation(DSMotion.quickFade, value: isHovered)
    }
}

private extension View {
    func shadow(_ layer: Elevation.ShadowLayer) -> some View {
        shadow(color: .black.opacity(layer.opacity), radius: layer.blur / 2, y: layer.y)
    }
}

#Preview("Levels") {
    HStack(spacing: .space24) {
        ForEach(Elevation.allCases, id: \.self) { level in
            RoundedRectangle(cornerRadius: .radiusMedium).fill(Color.regularCard).elevation(level)
        }
        RoundedRectangle(cornerRadius: .radiusMedium).fill(Color.regularCard).elevation(.card, isHovered: true)
    }
    .frame(height: .size64)
    .padding(.space24)
}
