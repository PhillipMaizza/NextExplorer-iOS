import SwiftUI

/// Classic SwiftUI shake: `animatableData` sweeping from one integer to the next drives a
/// damped sine wave, so incrementing a `@State` counter under `withAnimation` triggers exactly
/// one shake burst. Use via `.shake(trigger:)` below rather than the raw modifier.
struct DSShakeEffect: GeometryEffect {
    static let defaultShakeCount: CGFloat = 3

    let travelDistance: CGFloat
    let numberOfShakes: CGFloat
    let animatableData: CGFloat

    init(
        travelDistance: CGFloat = .size16,
        numberOfShakes: CGFloat = DSShakeEffect.defaultShakeCount,
        animatableData: CGFloat
    ) {
        self.travelDistance = travelDistance
        self.numberOfShakes = numberOfShakes
        self.animatableData = animatableData
    }

    func effectValue(size _: CGSize) -> ProjectionTransform {
        let translation = travelDistance * sin(animatableData * .pi * numberOfShakes)
        return ProjectionTransform(CGAffineTransform(translationX: translation, y: 0))
    }
}

public extension View {
    /// Shakes horizontally once each time `trigger` changes: increment it under
    /// `withAnimation` (e.g. on a validation failure) to play a shake burst.
    func shake(trigger: CGFloat) -> some View {
        modifier(MotionAwareShake(trigger: trigger))
    }
}

private struct MotionAwareShake: ViewModifier {
    let trigger: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.modifier(DSShakeEffect(animatableData: reduceMotion ? .zero : trigger))
    }
}
