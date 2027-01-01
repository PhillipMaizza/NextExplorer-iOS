import CoreModels
import DesignSystem
import Localization
import NXTSwiftUI
import SwiftUI

private enum Constants {
    static let iconSize: CGFloat = 26
    static let titledIconSize: CGFloat = 21
}

/// A tab bar item: the title with a smaller glyph when "Show Tab Labels" is on, the full size icon on
/// its own otherwise. The title carries the accessibility label in both modes.
struct MainTabBarLabel: View {
    let shouldShowTitle: Bool
    let title: String
    let icon: Image
    let identifier: String

    var body: some View {
        if shouldShowTitle {
            Label {
                Text(title)
            } icon: {
                icon.sized(Constants.titledIconSize)
            }
            .accessibilityLabel(title)
            .accessibilityIdentifier(identifier)
        } else {
            icon.sized(Constants.iconSize)
                .accessibilityLabel(title)
                .accessibilityIdentifier(identifier)
        }
    }
}

extension MainTabBarLabel {
    init(tab: MainTabFeature.Tab, isSelected: Bool, shouldShowTitle: Bool) {
        self.init(
            shouldShowTitle: shouldShowTitle,
            title: tab.title,
            icon: tab.icon(isSelected: isSelected),
            identifier: tab.accessibilityIdentifier
        )
    }
}

#Preview("Icon only") {
    MainTabBarLabel(
        shouldShowTitle: false,
        title: L10n.Tab.offline,
        icon: IconKit.availableOffline,
        identifier: AccessibilityIdentifiers.Tab.downloads
    )
    .frame(width: .space32, height: .space32)
}

#Preview("With title") {
    MainTabBarLabel(
        shouldShowTitle: true,
        title: L10n.Tab.offline,
        icon: IconKit.availableOffline,
        identifier: AccessibilityIdentifiers.Tab.downloads
    )
}

#Preview("Selected, with title") {
    MainTabBarLabel(tab: .favorites, isSelected: true, shouldShowTitle: true)
}
