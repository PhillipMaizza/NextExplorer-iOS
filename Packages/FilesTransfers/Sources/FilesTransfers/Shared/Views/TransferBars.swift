import DesignSystem
import Localization
import SwiftUI

/// Shared flags/metrics so screens deep in the tree can reserve bottom scroll clearance for
/// the app level upload bar without plumbing `MainTabFeature`'s state down to them.
public enum UploadBarChrome {
    /// `@Shared(.inMemory)` key: `true` while a bar is on screen. Written by `MainTabView`,
    /// read by list screens for their bottom inset.
    public static let visibilityKey = "uploadBarVisible"
    /// `@Shared(.inMemory)` key: the bar's live rendered height (content + padding), written by
    /// `MainTabView` from a `GeometryReader`. `fallbackHeight` is only the first frame stand in
    /// before that measurement lands, and the ceiling if measurement ever reads zero.
    public static let heightKey = "uploadBarHeight"
    public static let fallbackHeight: CGFloat = .size72
    /// Gap a list leaves between its last row and the floating bar.
    public static let gap: CGFloat = .space16
}

/// The failure of a finished run as a notice card with a Retry link; `onDismiss` clears it.
public struct TransferFailedBar: View {
    let label: String
    let onRetry: () -> Void
    let onDismiss: () -> Void

    public init(label: String, onRetry: @escaping () -> Void, onDismiss: @escaping () -> Void) {
        self.label = label
        self.onRetry = onRetry
        self.onDismiss = onDismiss
    }

    public var body: some View {
        DSNoticeCard(
            .notice(label, reason: nil, style: .failure, actionTitle: L10n.Common.retry, action: onRetry),
            onAction: onRetry,
            onClose: onDismiss
        )
        .accessibilityAction(named: Text(L10n.Common.close), onDismiss)
    }
}

/// A thin bar with a sliding segment, for transfers whose total size isn't known.
struct IndeterminateProgressBar: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isAnimating = false

    private enum Metrics {
        static let height: CGFloat = .size4
        static let segmentFraction: CGFloat = 0.35
        static let duration: Double = 1.1
        static let trackOpacity: Double = 0.2
    }

    var body: some View {
        GeometryReader { proxy in
            let segment = proxy.size.width * Metrics.segmentFraction
            Capsule()
                .fill(Color.positive.opacity(Metrics.trackOpacity))
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(Color.positive)
                        .frame(width: segment)
                        .offset(x: isAnimating ? proxy.size.width : (reduceMotion ? 0 : -segment))
                        .animation(
                            reduceMotion ? nil : DSMotion.loop(duration: Metrics.duration),
                            value: isAnimating
                        )
                }
                .clipShape(Capsule())
        }
        .frame(height: Metrics.height)
        .onAppear { isAnimating = !reduceMotion }
    }
}

#Preview("Failed") {
    TransferFailedBar(label: "3 downloads failed", onRetry: {}, onDismiss: {})
        .padding()
}
