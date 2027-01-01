import DesignSystem
import Localization
import SwiftUI

/// A menu item that turns something on (Available Offline, Add to Favorites) and, once it is on,
/// takes it off. Taking it off reads as a removal, red like Delete: menu glyphs follow the tint, not
/// the role, so the red is set on both, one system red so glyph and title match.
public struct RemovableMenuButton: View {
    public init(title: String, icon: Image, isRemoval: Bool, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.isRemoval = isRemoval
        self.action = action
    }

    let title: String
    let icon: Image
    let isRemoval: Bool
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    public var body: some View {
        Button(role: isRemoval ? .destructive : nil, action: action) {
            Label { titleText } icon: { iconView }
        }
        .tint(isRemoval ? Color.red : isEnabled ? Color.primaryDS : Color.regularChromeDisabled)
    }

    @ViewBuilder
    private var iconView: some View {
        if isRemoval {
            icon.foregroundStyle(Color.red)
        } else {
            icon
        }
    }

    @ViewBuilder
    private var titleText: some View {
        if isRemoval {
            Text(title).foregroundStyle(Color.red)
        } else {
            #if os(macOS)
                Text(title)
            #elseif os(iOS)
                Text(title).foregroundStyle(Color.primaryDS)
            #endif
        }
    }
}

#Preview("Add and remove") {
    Menu(L10n.Common.more) {
        RemovableMenuButton(
            title: L10n.Browse.actionAvailableOffline,
            icon: IconKit.availableOffline,
            isRemoval: false
        ) {}
        RemovableMenuButton(
            title: L10n.Browse.actionRemoveFromFavorites,
            icon: IconKit.starFill,
            isRemoval: true
        ) {}
    }
    .padding()
    .background(Color.backgroundPrimary)
}
