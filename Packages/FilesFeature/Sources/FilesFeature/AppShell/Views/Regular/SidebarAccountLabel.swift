import DesignSystem
import FilesSupport
import SwiftUI

private enum Metrics {
    static let rowRadius: CGFloat = .radiusControl
    static let avatarSize: CGFloat = .size32
    static let chevronSize: CGFloat = .iconSmall
    static let railAvatarSize: CGFloat = .size36
    static let serverMinimumScale: CGFloat = 0.65
}

struct SidebarAccountLabel: View {
    let displayName: String
    let server: String?
    var isOpen = false
    @Environment(\.isSidebarRail) private var isRail
    @State private var isHovered = false

    var body: some View {
        if isRail {
            AvatarView.person(displayName, size: Metrics.railAvatarSize)
                .frame(width: SidebarRail.item, height: SidebarRail.item)
                .contentShape(Rectangle())
                .frame(maxWidth: .infinity)
                .help(SidebarHelp.account(displayName: displayName, server: server))
        } else {
            label
        }
    }

    private var label: some View {
        HStack(spacing: .space12) {
            AvatarView.person(displayName, size: Metrics.avatarSize)
            VStack(alignment: .leading, spacing: .space2) {
                Text(displayName)
                    .type(.body2(.semibold))
                    .foregroundStyle(Color.regularChromeText)
                    .lineLimit(1)
                if let server {
                    Text(server)
                        .type(.body3(.regular))
                        .foregroundStyle(Color.regularChromeSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(Metrics.serverMinimumScale)
                        .truncationMode(.middle)
                }
            }
            Spacer(minLength: .zero)
            IconKit.chevronUpDown
                .resizable()
                .scaledToFit()
                .frame(width: Metrics.chevronSize, height: Metrics.chevronSize)
                .foregroundStyle(Color.regularChromeSecondary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, .space12)
        .padding(.vertical, .space8)
        .background(
            RoundedRectangle(cornerRadius: Metrics.rowRadius, style: .continuous)
                .fill(
                    isOpen
                        ? Color.regularSelection
                        : isHovered ? Color.regularChromeButton : Color
                            .regularChromeHover
                )
        )
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
    }
}

#Preview("Account") {
    VStack(spacing: .space8) {
        SidebarAccountLabel(displayName: "Phillip Maizza", server: "nextexplorer.example.com")
        SidebarAccountLabel(displayName: "jdoe", server: nil)
        SidebarAccountLabel(displayName: "Phillip Maizza", server: "nextexplorer.example.com", isOpen: true)
    }
    .padding()
    .frame(width: SidebarWidth.ideal)
    .background(Color.regularChrome)
}

#Preview("Account, rail") {
    SidebarAccountLabel(displayName: "Phillip Maizza", server: "nextexplorer.example.com")
        .environment(\.isSidebarRail, true)
        .padding()
        .background(Color.regularChrome)
}
