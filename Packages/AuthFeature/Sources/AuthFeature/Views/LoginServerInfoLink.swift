#if os(macOS)
    import DesignSystem
    import Localization
    import SwiftUI

    struct LoginServerInfoLink: View {
        let action: () -> Void

        var body: some View {
            LoginLinkButton(
                title: L10n.Login.serverInfoTitle,
                icon: IconKit.help,
                style: .custom(.accent),
                iconColor: .accentText,
                action: action
            )
            .accessibilityHint(L10n.Login.serverInfoAccessibility)
        }
    }

    #Preview("Server info link") {
        LoginServerInfoLink {}
            .padding()
    }
#endif
