import Localization
import SwiftUI

private enum Constants {
    static let spacing: CGFloat = .space16
    static let iconSize: CGFloat = .superIcon
    /// A slow, subtle breathing pulse on the icon so an empty/error screen feels alive rather than
    /// static. Disabled under Reduce Motion.
    static let pulseScale: CGFloat = 1.05
    static let pulseDuration: Double = 2.4
}

private enum EntrancePhase {
    case entering
    case settled

    var iconScale: CGFloat {
        switch self {
        case .entering: 1
        case .settled: Constants.pulseScale
        }
    }

    var contentOpacity: Double {
        switch self {
        case .entering: 0
        case .settled: 1
        }
    }

    var contentOffset: CGFloat {
        switch self {
        case .entering: .space8
        case .settled: 0
        }
    }
}

/// The icon and message placeholder shown across the app for load error, empty and no
/// search results states. Pass `retry` for the error case, since an empty error list often
/// can't be pulled to refresh and needs its own button. `BrowseContentView`'s no search
/// results state composes this with its own trailing "Search everywhere" content instead.
public struct EmptyStateView: View {
    let icon: Image
    let message: String
    var retry: (() -> Void)?

    public init(icon: Image, message: String, retry: (() -> Void)? = nil) {
        self.icon = icon
        self.message = message
        self.retry = retry
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase = EntrancePhase.entering

    public var body: some View {
        #if os(macOS)
            ContentUnavailableView {
                Label { Text(message) } icon: { icon }
            } actions: {
                if let retry {
                    Button(L10n.Common.retry, action: retry)
                        .buttonStyle(.macDS(.primary, size: .small))
                }
            }
        #else
            if let retry {
                failedGuide(retry)
            } else {
                phoneBody
            }
        #endif
    }

    private var contentPhase: EntrancePhase {
        reduceMotion ? .settled : phase
    }

    private func failedGuide(_ retry: @escaping () -> Void) -> some View {
        let parts = Self.headlineAndDetail(message)
        return EmptyGuide(title: parts.headline) {
            EmptyGuideTile(icon: icon, tone: .negative)
        } detail: {
            if let detail = parts.detail {
                Text(detail)
                    .type(.body1(.regular), style: .secondary)
            }
            DSButton(L10n.Common.retry, style: .primary, action: retry)
                .fixedSize()
                .padding(.top, .space16)
        }
    }

    static func headlineAndDetail(_ message: String) -> (headline: String, detail: String?) {
        guard let end = message.range(of: ". ") else { return (message, nil) }
        let detail = message[end.upperBound...].trimmingCharacters(in: .whitespaces)
        return (String(message[..<end.lowerBound]) + ".", detail.isEmpty ? nil : detail)
    }

    private var phoneBody: some View {
        VStack(spacing: Constants.spacing) {
            icon
                .resizable()
                .scaledToFit()
                .foregroundColor(.secondaryDS)
                .frame(width: Constants.iconSize, height: Constants.iconSize)
                .animation(reduceMotion
                    ? nil
                    : DSMotion.pulse(duration: Constants.pulseDuration))
                {
                    $0.scaleEffect(phase.iconScale)
                }
            Text(message).type(.body1(.regular), style: .secondary)
            if let retry {
                RetryLinkButton(action: retry)
            }
        }
        .padding(.horizontal, .space16)
        .multilineTextAlignment(.center)
        // Gentle fade + rise on first appear, then start the breathing loop. Scoped animations
        // (not value based) so the view's first layout is never animated along with them.
        .animation(DSMotion.appear) {
            $0
                .opacity(contentPhase.contentOpacity)
                .offset(y: contentPhase.contentOffset)
        }
        .onAppear {
            phase = .settled
        }
    }
}

#Preview("Error") {
    EmptyStateView(icon: IconKit.warning, message: "Couldn't reach the server.", retry: {})
}

#Preview("No items") {
    EmptyStateView(icon: IconKit.folder, message: "This folder is empty.")
}

#Preview("No search results") {
    EmptyStateView(icon: IconKit.search, message: "No matches for \u{201C}vacation\u{201D}.")
}

#Preview("Long message wraps and centers") {
    EmptyStateView(
        icon: IconKit.star,
        message: "Star folders in Browse to see them here. This message is intentionally long to exercise multiline centering."
    )
}
