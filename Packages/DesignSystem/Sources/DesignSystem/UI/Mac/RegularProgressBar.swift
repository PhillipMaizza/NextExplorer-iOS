import SwiftUI

public enum DSProgressState: Sendable {
    case running, done, failed

    var tint: Color {
        switch self {
        case .running: .accent
        case .done: .positive
        case .failed: .negative
        }
    }
}

public struct RegularProgressBar: View {
    private enum Metrics {
        static let segmentFraction: CGFloat = 0.35
        static let loopDuration: Double = 1.1
    }

    let value: Double?
    let state: DSProgressState
    let track: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isSliding = false

    public init(value: Double?, state: DSProgressState = .running, track: Color = .regularRaisedLine) {
        self.value = value
        self.state = state
        self.track = track
    }

    public var body: some View {
        GeometryReader { proxy in
            Capsule()
                .fill(track)
                .overlay(alignment: .leading) { fill(width: proxy.size.width) }
                .clipShape(Capsule())
        }
        .frame(height: .size6)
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
        RegularProgressBar(value: 0)
        RegularProgressBar(value: 0.42)
        RegularProgressBar(value: 1, state: .done)
        RegularProgressBar(value: 0.7, state: .failed)
        RegularProgressBar(value: nil)
    }
    .padding(.space24)
    .frame(width: 320)
    .background(Color.regularCard)
}
