import SwiftUI

public enum DSProgressState: Sendable {
    case running, done, failed

    var tint: Color {
        switch self {
        case .running: .accentText
        case .done: .positive
        case .failed: .negative
        }
    }
}

public struct DSProgressBar: View {
    private enum Metrics {
        static let segmentFraction: CGFloat = 0.35
        static let loopDuration: Double = 1.1
    }

    let value: Double?
    let state: DSProgressState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isSliding = false

    public init(value: Double?, state: DSProgressState = .running) {
        self.value = value
        self.state = state
    }

    public var body: some View {
        GeometryReader { proxy in
            Capsule()
                .fill(Color.regularRaisedLine)
                .overlay(alignment: .leading) { fill(width: proxy.size.width) }
                .clipShape(Capsule())
        }
        .frame(height: .size6)
        .glowsWhenRedacted()
        .onChange(of: value == nil, initial: true) { _, isIndeterminate in
            isSliding = isIndeterminate && !reduceMotion
        }
        .accessibilityRepresentation {
            if let value {
                ProgressView(value: min(max(value, 0), 1))
            } else {
                ProgressView()
            }
        }
    }

    @ViewBuilder
    private func fill(width: CGFloat) -> some View {
        if let value {
            Capsule()
                .fill(state.tint)
                .frame(width: width * min(max(value, 0), 1))
        } else {
            let segment = width * Metrics.segmentFraction
            Capsule()
                .fill(state.tint)
                .frame(width: segment)
                .offset(x: isSliding ? width : (reduceMotion ? 0 : -segment))
                .animation(reduceMotion ? nil : DSMotion.loop(duration: Metrics.loopDuration), value: isSliding)
        }
    }
}

#Preview("Progress") {
    VStack(spacing: .space16) {
        DSProgressBar(value: 0)
        DSProgressBar(value: 0.42)
        DSProgressBar(value: 1, state: .done)
        DSProgressBar(value: 0.7, state: .failed)
        DSProgressBar(value: nil)
    }
    .padding(.space24)
    .frame(width: 320)
    .background(Color.regularCard)
}
