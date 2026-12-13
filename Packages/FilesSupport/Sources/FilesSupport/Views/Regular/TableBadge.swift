import DesignSystem
import Localization
import SwiftUI

public struct TableBadge: View {
    public init(image: Image, label: String, tint: Color = Color.accent) {
        self.image = image

        self.label = label
        self.tint = tint
    }

    public let image: Image
    let label: String
    var tint = Color.accent

    public var body: some View {
        TableFolderIcon(image: image, tint: tint, size: BrowseTableMetrics.badgeSize)
            .accessibilityLabel(label)
    }
}

#Preview("Badges") {
    HStack {
        TableBadge(image: IconKit.homeFill, label: L10n.Settings.rowOpensAtLaunch)
        TableBadge(image: IconKit.downloadFill, label: L10n.Offline.badgeAvailable, tint: .tertiaryDS)
        TableBadge(image: IconKit.starFill, label: L10n.Favorites.accessibilityBadge)
    }
    .padding()
}
