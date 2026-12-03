import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    static let iconSize: CGFloat = .size20
    static let tint: Double = .opacityWash
}

struct SearchFailedBanner: View {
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
            Text(L10n.EmptyGuide.searchFailedBanner)
                .type(.body2(.semibold), style: .primaryOnSurface)
                .frame(maxWidth: .infinity, alignment: .leading)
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

#Preview("Banner") {
    SearchFailedBanner {}
        .frame(width: 900)
        .background(Color.macCard)
        .macPalette()
}

#Preview("Banner, dark") {
    SearchFailedBanner {}
        .frame(width: 900)
        .background(Color.macCard)
        .macPalette()
        .preferredColorScheme(.dark)
}
