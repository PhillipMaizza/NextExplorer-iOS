#if os(macOS)
    import DesignSystem
    import Localization
    import SwiftUI

    struct MacTableBadge: View {
        let image: Image
        let label: String

        var body: some View {
            MacTableFolderIcon(image: image, tint: Color.accent, size: MacBrowseTableMetrics.badgeSize)
                .accessibilityLabel(label)
        }
    }

    #Preview("Badges") {
        HStack {
            MacTableBadge(image: IconKit.homeFill, label: L10n.Settings.rowOpensAtLaunch)
            MacTableBadge(image: IconKit.availableOffline, label: L10n.Offline.badgeAvailable)
            MacTableBadge(image: IconKit.starFill, label: L10n.Favorites.accessibilityBadge)
        }
        .padding()
    }
#endif
