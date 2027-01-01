import SwiftUI

private enum Constants {
    static let cycleDuration: Double = 1.4
    static let framesPerSecond: Double = 30
    static let faintOpacity: Double = 0.3
}

private extension EnvironmentValues {
    @Entry var isInsideGlow = false
}

public extension View {
    /// Fades the view to a faint tone and back, forever: a loading skeleton. Pair with
    /// `.redacted(reason: .placeholder)` so real content collapses to plain bars first. The phase
    /// comes from the clock, so every row on screen glows together.
    func glowing() -> some View {
        modifier(GlowModifier())
    }

    func glowsWhenRedacted() -> some View {
        modifier(RedactedGlowModifier())
    }

    func capsuleWhenRedacted() -> some View {
        modifier(RedactedCapsuleModifier())
    }
}

private struct RedactedGlowModifier: ViewModifier {
    @Environment(\.redactionReasons) private var redactionReasons

    func body(content: Content) -> some View {
        if redactionReasons.contains(.placeholder) {
            content.glowing()
        } else {
            content
        }
    }
}

private struct RedactedCapsuleModifier: ViewModifier {
    @Environment(\.redactionReasons) private var redactionReasons

    func body(content: Content) -> some View {
        if redactionReasons.contains(.placeholder) {
            content
                .hidden()
                .overlay { Capsule().fill(Color.primaryDS.opacity(.opacityWash)).glowing() }
        } else {
            content
        }
    }
}

private struct GlowModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isInsideGlow) private var isInsideGlow

    func body(content: Content) -> some View {
        if reduceMotion || isInsideGlow {
            content
        } else {
            TimelineView(.animation(minimumInterval: 1 / Constants.framesPerSecond)) { context in
                content.opacity(Self.opacity(at: context.date))
            }
            .environment(\.isInsideGlow, true)
        }
    }

    private static func opacity(at date: Date) -> Double {
        let cycles = date.timeIntervalSinceReferenceDate / Constants.cycleDuration
        let strength = (1 + cos(cycles * 2 * .pi)) / 2
        return Constants.faintOpacity + (1 - Constants.faintOpacity) * strength
    }
}

#Preview {
    VStack(alignment: .leading, spacing: .space16) {
        ForEach(0 ..< 5, id: \.self) { _ in
            HStack(spacing: .space12) {
                RoundedRectangle(cornerRadius: .radiusSmall)
                    .frame(width: .size24, height: .size24)
                VStack(alignment: .leading, spacing: .space8) {
                    RoundedRectangle(cornerRadius: .radiusXSmall).frame(width: .size96, height: .size12)
                    RoundedRectangle(cornerRadius: .radiusXSmall).frame(width: .size64, height: .size12)
                }
            }
            .foregroundStyle(Color.secondaryDS)
        }
    }
    .glowing()
    .padding(.space16)
}
