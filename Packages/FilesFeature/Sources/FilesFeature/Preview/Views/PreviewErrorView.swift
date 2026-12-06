import DesignSystem
import Localization
import SwiftUI

private enum Constants {
    static let spacing: CGFloat = .space16
}

/// A preview that could not load: the warning, the reason, and a retry when the load can be asked
/// again, so a passing network error is not a dead end that forces closing the preview.
struct PreviewErrorView: View {
    let message: String
    var onRetry: (() -> Void)?

    @Environment(\.previewFallback) private var peekFallback

    var body: some View {
        #if os(macOS)
            if let peekFallback {
                MacPeekFileSummary(
                    item: peekFallback.item,
                    serverURL: peekFallback.serverURL,
                    message: message,
                    onRetry: onRetry
                )
            } else {
                notice
            }
        #elseif os(iOS)
            if let peekFallback {
                PreviewFailureView(
                    item: peekFallback.item,
                    serverURL: peekFallback.serverURL,
                    message: message,
                    onRetry: onRetry
                )
            } else {
                notice
            }
        #endif
    }

    private var notice: some View {
        DSNote(
            message,
            kind: .error,
            actionTitle: onRetry == nil ? nil : L10n.Common.retry,
            action: { onRetry?() }
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, .space16)
    }
}

#Preview("With retry") {
    PreviewErrorView(message: L10n.TextPreview.loadFailed, onRetry: {})
}

#Preview("Without retry") {
    PreviewErrorView(message: L10n.Gallery.loadFailed)
}
