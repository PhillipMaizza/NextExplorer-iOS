import Localization
import SwiftUI

public struct TransferRing {
    public enum Activity: Equatable {
        case running(Double?)
        case paused
        case failed
    }

    let activity: Activity
    let hasFailures: Bool
    let failureLabel: String
    let onFrameChange: (CGRect) -> Void
    let open: () -> Void

    public init(
        activity: Activity,
        hasFailures: Bool,
        failureLabel: String = L10n.ShareUpload.notificationAllFailedTitle,
        onFrameChange: @escaping (CGRect) -> Void = { _ in },
        open: @escaping () -> Void
    ) {
        self.activity = activity
        self.hasFailures = hasFailures
        self.failureLabel = failureLabel
        self.onFrameChange = onFrameChange
        self.open = open
    }
}

public extension EnvironmentValues {
    @Entry var transferRing: TransferRing?
}

#if os(iOS)
    import CoreModels
    import DesignSystem

    private enum Metrics {
        static let size: CGFloat = .size32
        static let lineWidth: CGFloat = 3
        static let glyph: CGFloat = .size16
        static let failureGlyph: CGFloat = .size24
        static let trackOpacity: Double = 0.25
        static let minArcFraction = 0.03
        static let percentScale: CGFloat = 0.5
        static let percent = FloatingPointFormatStyle<Double>.Percent.percent.precision(.fractionLength(0))
    }

    private struct TransferRingButton: View {
        let ring: TransferRing

        private var tint: Color {
            switch ring.activity {
            case .running: Color.accent
            case .paused: Color.secondaryDS
            case .failed: Color.negative
            }
        }

        private var progress: Double? {
            if case let .running(progress) = ring.activity { progress } else { nil }
        }

        var body: some View {
            Button(action: ring.open) {
                ZStack {
                    if ring.activity != .failed {
                        Circle().stroke(tint.opacity(Metrics.trackOpacity), lineWidth: Metrics.lineWidth)
                    }
                    switch ring.activity {
                    case .paused:
                        glyph(IconKit.pause, size: Metrics.glyph)
                    case .failed:
                        glyph(IconKit.error, size: Metrics.failureGlyph)
                    case .running(nil):
                        DSSpinner(size: .small, color: tint)
                    case let .running(progress?):
                        Circle()
                            .trim(from: 0, to: max(progress, Metrics.minArcFraction))
                            .stroke(tint, style: StrokeStyle(lineWidth: Metrics.lineWidth, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        if ring.hasFailures {
                            IconKit.error
                                .iconFrame(Metrics.glyph)
                                .foregroundStyle(Color.negative)
                        } else {
                            Text(progress, format: Metrics.percent)
                                .type(.badge, style: .primaryOnSurface)
                                .minimumScaleFactor(Metrics.percentScale)
                                .lineLimit(1)
                                .padding(.space4)
                        }
                    }
                }
                .frame(width: Metrics.size, height: Metrics.size)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { ring.onFrameChange($0) }
            }
            .accessibilityIdentifier(AccessibilityIdentifiers.Transfers.ring)
            .accessibilityLabel(L10n.Transfers.title)
            .accessibilityValue(accessibilityValue)
        }

        private func glyph(_ icon: Image, size: CGFloat) -> some View {
            icon.resizable().scaledToFit().foregroundStyle(tint).frame(width: size, height: size)
        }

        private var accessibilityValue: String {
            switch ring.activity {
            case .paused: L10n.Uploads.statusWaiting
            case .failed: ring.failureLabel
            case .running: progress?.formatted(Metrics.percent) ?? ""
            }
        }
    }

    #Preview {
        NavigationStack {
            Color.clear.transferRingToolbar()
        }
        .environment(\.transferRing, TransferRing(activity: .running(0.4), hasFailures: true, open: {}))
    }

    struct TransferRingItem: View {
        @Environment(\.transferRing) private var ring

        var body: some View {
            if let ring {
                TransferRingButton(ring: ring)
            }
        }
    }

    private struct TransferRingToolbar: ViewModifier {
        let isShown: Bool
        @Environment(\.transferRing) private var ring
        @Environment(\.isRegularLayout) private var isRegularLayout

        func body(content: Content) -> some View {
            content.toolbar {
                if isShown, let ring {
                    PadToolbarSpacer()
                    ToolbarItem(placement: .topBarTrailing) { TransferRingButton(ring: ring) }
                    if isRegularLayout {
                        PadToolbarSpacer()
                    }
                }
            }
        }
    }

    public extension View {
        func transferRingToolbar(isShown: Bool = true) -> some View {
            modifier(TransferRingToolbar(isShown: isShown))
        }
    }
#else
    public extension View {
        func transferRingToolbar() -> some View {
            self
        }
    }
#endif
