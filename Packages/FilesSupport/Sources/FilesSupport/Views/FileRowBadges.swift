import DesignSystem
import Localization
import SwiftUI

struct FileRowBadges: View {
    let isLaunchFolder: Bool
    let isAvailableOffline: Bool
    let isFavorite: Bool

    var body: some View {
        if isLaunchFolder {
            IconKit.homeFill
                .resizable()
                .scaledToFit()
                .foregroundStyle(Color.accent)
                .frame(width: .iconXSmall, height: .iconXSmall)
                .symbolEffect(.bounce, value: isLaunchFolder)
                .transition(.scale.combined(with: .opacity))
                .accessibilityLabel(L10n.Settings.rowOpensAtLaunch)
        }

        if isAvailableOffline {
            IconKit.downloadFill
                .resizable()
                .scaledToFit()
                .foregroundStyle(Color.tertiaryDS)
                .opacity(.opacityHalf)
                .frame(width: .iconXSmall, height: .iconXSmall)
                .symbolEffect(.bounce, value: isAvailableOffline)
                .transition(.scale.combined(with: .opacity))
                .accessibilityLabel(L10n.Offline.badgeAvailable)
        }

        if isFavorite {
            IconKit.starFill
                .resizable()
                .scaledToFit()
                .foregroundStyle(Color.accent)
                .frame(width: .iconXSmall, height: .iconXSmall)
                .symbolEffect(.bounce, value: isFavorite)
                .transition(.scale.combined(with: .opacity))
                .accessibilityLabel(L10n.Favorites.accessibilityBadge)
        }
    }
}

#Preview {
    HStack {
        FileRowBadges(isLaunchFolder: true, isAvailableOffline: true, isFavorite: true)
    }
    .padding()
}
