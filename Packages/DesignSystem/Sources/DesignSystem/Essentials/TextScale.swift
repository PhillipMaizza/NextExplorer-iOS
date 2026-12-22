import SwiftUI

enum TextScale {
    static let range: ClosedRange<CGFloat> = 1 ... 1.4
    static let largestScaledPointSize: CGFloat = 32

    static let largeControlsFrom: CGFloat = 1.15
    static let extraLargeControlsFrom: CGFloat = 1.3

    static func clamped(_ scale: CGFloat) -> CGFloat {
        min(max(scale, range.lowerBound), range.upperBound)
    }

    static func controlSize(_ scale: CGFloat) -> ControlSize {
        switch clamped(scale) {
        case extraLargeControlsFrom...: .extraLarge
        case largeControlsFrom...: .large
        default: .regular
        }
    }

    static func pointSize(_ size: CGFloat, scale: CGFloat) -> CGFloat {
        guard size < largestScaledPointSize else { return size }
        return min(size * clamped(scale), largestScaledPointSize)
    }
}

public enum ControlHeight: CaseIterable, Sendable {
    case mini
    case small
    case regular
    case medium
    case large
    case xLarge
    case xxLarge
    case formRow

    public var points: CGFloat {
        switch self {
        case .mini: 24
        case .small: 28
        case .regular: .size32
        case .medium: .size36
        case .large: .size40
        case .xLarge: .size44
        case .xxLarge: .size48
        case .formRow: 52
        }
    }

    public func points(scale: CGFloat) -> CGFloat {
        points * TextScale.clamped(scale)
    }

    public func points(ofRows count: Int) -> CGFloat {
        CGFloat(count) * points + CGFloat(max(count - 1, 0)) * .borderWidthHairline
    }
}

public extension EnvironmentValues {
    @Entry var regularTextScale: CGFloat = 1
}

public extension View {
    func regularTextScale(_ scale: CGFloat) -> some View {
        environment(\.regularTextScale, TextScale.clamped(scale))
            .controlSize(TextScale.controlSize(scale))
    }

    func regularMinHeight(_ height: ControlHeight) -> some View {
        modifier(ScaledFrame(base: height.points, shape: .minHeight))
    }

    func regularMinHeight(points: CGFloat) -> some View {
        modifier(ScaledFrame(base: points, shape: .minHeight))
    }

    func regularHeight(points: CGFloat) -> some View {
        modifier(ScaledFrame(base: points, shape: .height))
    }

    func regularWidth(_ width: CGFloat) -> some View {
        modifier(ScaledFrame(base: width, shape: .width))
    }

    func regularSquare(_ side: CGFloat) -> some View {
        modifier(ScaledFrame(base: side, shape: .square))
    }
}

@propertyWrapper
struct ControlScale: DynamicProperty {
    #if os(iOS)
        private static let range: ClosedRange<CGFloat> = 1 ... 2
        private static let lineHeight: CGFloat = .size20
        @ScaledMetric(relativeTo: .body) private var dynamicScale: CGFloat = 1

        var wrappedValue: CGFloat {
            min(max(dynamicScale, Self.range.lowerBound), Self.range.upperBound)
        }

        func height(_ base: CGFloat) -> CGFloat {
            base + Self.lineHeight * (wrappedValue - 1)
        }
    #else
        @Environment(\.regularTextScale) private var textScale

        var wrappedValue: CGFloat {
            TextScale.clamped(textScale)
        }

        func height(_ base: CGFloat) -> CGFloat {
            base * wrappedValue
        }
    #endif
}

private struct ScaledFrame: ViewModifier {
    enum Shape {
        case minHeight
        case height
        case square
        case width
    }

    let base: CGFloat
    let shape: Shape
    @ControlScale private var scale

    func body(content: Content) -> some View {
        let side = base * scale
        switch shape {
        case .minHeight: content.frame(minHeight: _scale.height(base))
        case .height: content.frame(height: _scale.height(base))
        case .square: content.frame(width: side, height: side)
        case .width: content.frame(width: side)
        }
    }
}
