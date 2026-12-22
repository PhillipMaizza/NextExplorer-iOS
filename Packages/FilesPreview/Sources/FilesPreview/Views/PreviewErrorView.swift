import DesignSystem
import Localization
import SwiftUI

private enum Constants {
    static let spacing: CGFloat = .space16
}

#if os(macOS)
    private typealias FailurePage = MacPeekFileSummary
#elseif os(iOS)
    private typealias FailurePage = PreviewFailureView
#endif

/// A preview that could not load: the warning, the reason, and a retry when the load can be asked
/// again, so a passing network error is not a dead end that forces closing the preview.
struct PreviewErrorView: View {
    let message: String
    var onRetry: (() -> Void)?

    @Environment(\.previewFallback) private var peekFallback

    var body: some View {
        if let peekFallback {
            FailurePage(
                item: peekFallback.item,
                serverURL: peekFallback.serverURL,
                message: message,
                onRetry: onRetry
            )
        } else {
            #if os(iOS)
                EmptyStateView(icon: IconKit.error, message: message, retry: onRetry)
            #else
                notice
            #endif
        }
    }

    #if os(macOS)
        private var notice: some View {
            DSNote(
                message,
                kind: .error,
                actionTitle: onRetry == nil ? nil : L10n.Common.retry,
                actionStyle: .link,
                action: { onRetry?() }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, .space16)
        }
    #endif
}

#Preview("With retry") {
    PreviewErrorView(message: L10n.TextPreview.loadFailed, onRetry: {})
}

#Preview("Without retry") {
    PreviewErrorView(message: L10n.Gallery.loadFailed)
}
