import DesignSystem
import Localization
import SwiftUI

struct TableBadge: View {
    let image: Image
    let label: String

    var body: some View {
        TableFolderIcon(image: image, tint: Color.accent, size: BrowseTableMetrics.badgeSize)
            .accessibilityLabel(label)
    }
}

#Preview("Badges") {
    HStack {
        TableBadge(image: IconKit.homeFill, label: L10n.Settings.rowOpensAtLaunch)
        TableBadge(image: IconKit.availableOffline, label: L10n.Offline.badgeAvailable)
        TableBadge(image: IconKit.starFill, label: L10n.Favorites.accessibilityBadge)
    }
    .padding()
}
