import DesignSystem
import Localization
import SwiftUI

struct FileRowBadges: View {
    let isLaunchFolder: Bool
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

struct OfflineRowBadge: View {
    var body: some View {
        IconKit.downloadFill
            .resizable()
            .scaledToFit()
            .foregroundStyle(Color.secondaryDS)
            .frame(width: .iconXSmall, height: .iconXSmall)
            .transition(.scale.combined(with: .opacity))
            .accessibilityLabel(L10n.Offline.badgeAvailable)
    }
}

#Preview {
    HStack {
        FileRowBadges(isLaunchFolder: true, isFavorite: true)
        OfflineRowBadge()
    }
    .padding()
}
