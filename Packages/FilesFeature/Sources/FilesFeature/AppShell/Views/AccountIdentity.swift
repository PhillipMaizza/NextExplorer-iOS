import CoreModels
import DesignSystem
import SwiftUI

private enum Metrics {
    static let hostMinimumScale: CGFloat = 0.75
    static let addGlyph: CGFloat = .iconXSmall
}

struct AccountIdentity: View {
    let account: AccountSummary
    let avatarSize: CGFloat
    var nameWeight = Typography.Trait.semibold

    var body: some View {
        HStack(spacing: .space12) {
            AvatarView.person(account.displayName, size: avatarSize)
            VStack(alignment: .leading, spacing: .space2) {
                HStack(spacing: .space4) {
                    Text(account.displayName)
                        .type(.body2(nameWeight), style: .primaryOnSurface)
                        .lineLimit(1)
                    if account.isAdmin {
                        DSChip.admin()
                    }
                }
                if let server = account.serverSubtitle {
                    Text(server)
                        .type(.body3(.regular), style: .secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(Metrics.hostMinimumScale)
                        .truncationMode(.middle)
                }
            }
        }
    }
}

struct ActiveAccountCheck: View {
    let isShown: Bool

    var body: some View {
        if isShown {
            IconKit.checkmark
                .iconFrame(.iconXSmall)
                .foregroundStyle(Color.accentText)
                .accessibilityHidden(true)
        }
    }
}

struct AddAccountRing: View {
    let size: CGFloat

    var body: some View {
        Circle()
            .strokeBorder(Color.macChromeTertiary, style: .addAccountRing)
            .frame(width: size, height: size)
            .overlay {
                IconKit.plus
                    .resizable()
                    .scaledToFit()
                    .frame(width: Metrics.addGlyph, height: Metrics.addGlyph)
                    .foregroundStyle(Color.secondaryDS)
            }
            .accessibilityHidden(true)
    }
}

#Preview("Account identity") {
    let serverURL = URL(string: "https://nextexplorer.example.com") ?? URL(fileURLWithPath: "/")
    VStack(alignment: .leading, spacing: .space16) {
        HStack {
            AccountIdentity(
                account: AccountSummary(
                    id: "active",
                    username: "Jane Doe",
                    serverURL: serverURL,
                    isActive: true,
                    isAdmin: true
                ),
                avatarSize: .size36
            )
            ActiveAccountCheck(isShown: true)
        }
        AddAccountRing(size: .size36)
    }
    .padding(.space24)
}
