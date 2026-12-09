import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct FailureBanner: View {
    let title: String
    var detail: String?
    var inset: CGFloat = PaneInset.card
    let onRetry: () -> Void

    var body: some View {
        DSNote(
            detail ?? title,
            kind: .error,
            title: detail == nil ? nil : title,
            actionTitle: L10n.Common.retry,
            action: onRetry
        )
        .padding(.horizontal, inset)
        .padding(.vertical, .space8)
        .background(Color.regularCard)
    }
}

struct SavedCopyBanner: View {
    let fetchedAt: Date
    var reason: LoadFailure = .unreachable
    var inset: CGFloat = PaneInset.sectionHeader
    let onRetry: () -> Void
    @Environment(\.deviceNetwork) private var network

    var body: some View {
        FailureBanner(
            title: ListingFailedVariant(reason, network: network).title,
            detail: L10n.Browse.offlineBannerDetail(OfflineRelativeTime.string(from: fetchedAt)),
            inset: inset,
            onRetry: onRetry
        )
        .accessibilityIdentifier(AccessibilityIdentifiers.Browse.savedCopyBanner)
    }
}

#Preview("Search failed") {
    FailureBanner(title: L10n.EmptyGuide.searchFailedBanner) {}
        .frame(width: 900)
        .background(Color.regularCard)
        .regularPalette()
}

#Preview("Saved copy, server problem") {
    SavedCopyBanner(fetchedAt: .now.addingTimeInterval(-3600), reason: .serverProblem) {}
        .frame(width: 900)
        .background(Color.regularCard)
        .regularPalette()
}

#Preview("Saved copy, offline, dark") {
    SavedCopyBanner(fetchedAt: .now.addingTimeInterval(-3600)) {}
        .environment(\.deviceNetwork, .disconnected)
        .frame(width: 900)
        .background(Color.regularCard)
        .regularPalette()
        .preferredColorScheme(.dark)
}
