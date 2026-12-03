import CoreModels
import DesignSystem
import Localization
import SwiftUI

/// A tab bar item: the title with a smaller glyph when "Show Tab Labels" is on, the full size icon on
/// its own otherwise. The title carries the accessibility label in both modes.
struct MainTabBarLabel: View {
    let shouldShowTitle: Bool
    let title: String
    let icon: Image
    let smallIcon: Image
    let identifier: String

    var body: some View {
        if shouldShowTitle {
            Label {
                Text(title)
            } icon: {
                tabIcon(smallIcon)
            }
            .accessibilityLabel(title)
            .accessibilityIdentifier(identifier)
        } else {
            tabIcon(icon)
                .accessibilityLabel(title)
                .accessibilityIdentifier(identifier)
        }
    }

    private func tabIcon(_ image: Image) -> some View {
        image
            .resizable()
            .scaledToFit()
    }
}

extension MainTabBarLabel {
    /// The item for `tab`, filled while it is the selected one.
    init(tab: MainTabFeature.Tab, isSelected: Bool, shouldShowTitle: Bool) {
        self.init(
            shouldShowTitle: shouldShowTitle,
            title: tab.title,
            icon: tab.icon(isSelected: isSelected),
            smallIcon: tab.smallIcon(isSelected: isSelected),
            identifier: tab.accessibilityIdentifier
        )
    }
}

#Preview("Icon only") {
    MainTabBarLabel(
        shouldShowTitle: false,
        title: L10n.Tab.offline,
        icon: IconKit.tabDownloads,
        smallIcon: IconKit.tabDownloadsSmall,
        identifier: AccessibilityIdentifiers.Tab.downloads
    )
    .frame(width: .space32, height: .space32)
}

#Preview("With title") {
    MainTabBarLabel(
        shouldShowTitle: true,
        title: L10n.Tab.offline,
        icon: IconKit.tabDownloads,
        smallIcon: IconKit.tabDownloadsSmall,
        identifier: AccessibilityIdentifiers.Tab.downloads
    )
}

#Preview("Selected, with title") {
    MainTabBarLabel(tab: .favorites, isSelected: true, shouldShowTitle: true)
}
