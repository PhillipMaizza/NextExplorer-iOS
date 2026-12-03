import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    static let iconSize: CGFloat = .size20
    static let tint: Double = .opacityWash
    static let lineSpacing: CGFloat = .space2
}

struct FailureBanner: View {
    let title: String
    var detail: String?
    var inset: CGFloat = PaneInset.card
    let onRetry: () -> Void

    var body: some View {
        HStack(spacing: .space12) {
            IconKit.warning
                .resizable()
                .scaledToFit()
                .frame(width: Metrics.iconSize, height: Metrics.iconSize)
                .foregroundStyle(Color.negativeText)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Metrics.lineSpacing) {
                Text(title)
                    .type(.body2(.semibold), style: .primaryOnSurface)
                if let detail {
                    Text(detail)
                        .type(.body3(.regular), style: .secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Button(L10n.Common.retry, action: onRetry)
                .buttonStyle(.macDS(.primary, size: .small))
        }
        .padding(.horizontal, .space16)
        .padding(.vertical, .space12)
        .background {
            RoundedRectangle(cornerRadius: .radiusControl)
                .fill(Color.macCard)
                .overlay(RoundedRectangle(cornerRadius: .radiusControl).fill(Color.negative.opacity(Metrics.tint)))
        }
        .padding(.horizontal, inset)
        .padding(.vertical, .space8)
        .background(Color.macCard)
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
        .background(Color.macCard)
        .macPalette()
}

#Preview("Saved copy, server problem") {
    SavedCopyBanner(fetchedAt: .now.addingTimeInterval(-3600), reason: .serverProblem) {}
        .frame(width: 900)
        .background(Color.macCard)
        .macPalette()
}

#Preview("Saved copy, offline, dark") {
    SavedCopyBanner(fetchedAt: .now.addingTimeInterval(-3600)) {}
        .environment(\.deviceNetwork, .disconnected)
        .frame(width: 900)
        .background(Color.macCard)
        .macPalette()
        .preferredColorScheme(.dark)
}
