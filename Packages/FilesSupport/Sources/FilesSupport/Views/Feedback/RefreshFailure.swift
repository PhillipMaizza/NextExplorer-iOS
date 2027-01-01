import DesignSystem
import FilesClient
import Localization
import SwiftUI

public struct RefreshFailure: Equatable, Sendable {
    let reason: String
    let serial: Int
}

public extension RefreshFailure? {
    func next(_ error: FilesClientError) -> RefreshFailure {
        RefreshFailure(reason: error.userMessage, serial: (self?.serial ?? 0) + 1)
    }
}

public struct RefreshFailureNote: View {
    private let failure: RefreshFailure?
    private let onRetry: () -> Void
    @Environment(\.isRegularLayout) private var isRegularLayout

    public init(_ failure: RefreshFailure?, onRetry: @escaping () -> Void) {
        self.failure = failure
        self.onRetry = onRetry
    }

    public var body: some View {
        if isRegularLayout, let failure {
            FailureBanner(
                title: L10n.Error.refreshFailed,
                detail: failure.reason,
                inset: PaneInset.sectionHeader,
                onRetry: onRetry
            )
            .transition(.opacity)
        }
    }
}

private struct RefreshFailureToast: ViewModifier {
    let failure: RefreshFailure?
    @Environment(\.isRegularLayout) private var isRegularLayout
    @State private var toast: DSToastMessage?

    func body(content: Content) -> some View {
        content
            .dsToast($toast)
            .onChange(of: failure) { _, failure in
                if !isRegularLayout, let failure {
                    toast = .notice(L10n.Error.refreshFailed, reason: failure.reason, style: .failure)
                }
            }
    }
}

public extension View {
    func refreshFailureToast(_ failure: RefreshFailure?) -> some View {
        modifier(RefreshFailureToast(failure: failure))
    }
}

#Preview("Note") {
    RefreshFailureNote(RefreshFailure?.none.next(.offline)) {}
        .environment(\.screen, .padLandscape)
}
