import SwiftUI

public struct TransferRing {
    let progress: Double?
    let hasFailures: Bool
    let open: () -> Void

    public init(progress: Double?, hasFailures: Bool, open: @escaping () -> Void) {
        self.progress = progress
        self.hasFailures = hasFailures
        self.open = open
    }
}

public extension EnvironmentValues {
    @Entry var transferRing: TransferRing?
}

#if os(iOS)
    import DesignSystem
    import Localization

    private enum Metrics {
        static let size: CGFloat = .size32
        static let lineWidth: CGFloat = 3
    }

    private struct TransferRingButton: View {
        let ring: TransferRing

        private var tint: Color {
            ring.hasFailures ? Color.negative : Color.accent
        }

        var body: some View {
            Button(action: ring.open) {
                ZStack {
                    Circle().stroke(tint.opacity(0.25), lineWidth: Metrics.lineWidth)
                    if let progress = ring.progress {
                        Circle()
                            .trim(from: 0, to: ring.hasFailures ? 1 : max(progress, 0.03))
                            .stroke(tint, style: StrokeStyle(lineWidth: Metrics.lineWidth, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        Text(progress, format: .percent.precision(.fractionLength(0)))
                            .type(.caption(.bold), style: .primaryOnSurface)
                            .minimumScaleFactor(0.5)
                            .lineLimit(1)
                            .padding(.space2)
                    } else {
                        DSSpinner(size: .small, color: tint)
                    }
                }
                .frame(width: Metrics.size, height: Metrics.size)
            }
            .accessibilityLabel(L10n.Transfers.title)
            .accessibilityValue(ring.progress?.formatted(.percent.precision(.fractionLength(0))) ?? "")
        }
    }

    #Preview {
        NavigationStack {
            Color.clear.transferRingToolbar()
        }
        .environment(\.transferRing, TransferRing(progress: 0.4, hasFailures: false, open: {}))
    }

    private struct TransferRingToolbar: ViewModifier {
        @Environment(\.transferRing) private var ring

        func body(content: Content) -> some View {
            content.toolbar {
                if let ring {
                    ToolbarItem(placement: .topBarTrailing) { TransferRingButton(ring: ring) }
                }
            }
        }
    }

    public extension View {
        func transferRingToolbar() -> some View {
            modifier(TransferRingToolbar())
        }
    }
#else
    public extension View {
        func transferRingToolbar() -> some View {
            self
        }
    }
#endif
