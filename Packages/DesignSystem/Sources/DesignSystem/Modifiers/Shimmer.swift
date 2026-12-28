import SwiftUI

private enum Constants {
    static let sweepDuration: Double = 1.5
    static let bandWidthFraction: CGFloat = 0.7
    static let shineOpacity: Double = 0.75
    static let restingOpacity: Double = 0.75
}

public extension View {
    /// Holds the view at a low resting opacity and sweeps a soft highlight band across it,
    /// left to right, forever: a loading skeleton. Pair with `.redacted(reason: .placeholder)`
    /// so real content collapses to plain bars first. Under Reduce Motion the sweep is dropped
    /// and only the resting ghost remains.
    func shimmering() -> some View {
        modifier(ShimmerModifier())
    }

    func shimmersWhenRedacted() -> some View {
        modifier(RedactedShimmerModifier())
    }

    func capsuleWhenRedacted() -> some View {
        modifier(RedactedCapsuleModifier())
    }
}

private struct RedactedShimmerModifier: ViewModifier {
    @Environment(\.redactionReasons) private var redactionReasons

    func body(content: Content) -> some View {
        if redactionReasons.contains(.placeholder) {
            content.shimmering()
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
                .overlay { Capsule().fill(Color.primaryDS.opacity(.opacityWash)) }
        } else {
            content
        }
    }
}

private struct ShimmerModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(Constants.restingOpacity)
            .overlay {
                if !reduceMotion {
                    TimelineView(.animation) { context in
                        GeometryReader { proxy in
                            let bandWidth = proxy.size.width * Constants.bandWidthFraction
                            LinearGradient(
                                colors: [.clear, .white.opacity(Constants.shineOpacity), .clear],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                            .frame(width: bandWidth)
                            .offset(x: Self.phase(at: context.date) * (proxy.size.width + bandWidth))
                            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .leading)
                        }
                    }
                    .mask(content)
                    .blendMode(.plusLighter)
                    .allowsHitTesting(false)
                }
            }
    }

    /// -1 to 1 once per sweep, eased like the ease in out it replaces.
    private static func phase(at date: Date) -> CGFloat {
        let progress = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: Constants.sweepDuration)
            / Constants.sweepDuration
        let eased = progress * progress * (3 - 2 * progress)
        return CGFloat(eased * 2 - 1)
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
    .shimmering()
    .padding(.space16)
}
