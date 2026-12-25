import CoreModels
import DesignSystem
import Localization
import SampleData
import SwiftUI

private enum Metrics {
    static let hostMinimumScale: CGFloat = 0.75
    static let fullScale: CGFloat = 1
    static let addGlyph: CGFloat = .iconXSmall
}

public struct AccountIdentity: View {
    let account: AccountSummary
    let avatarSize: CGFloat
    var nameWeight = Typography.Trait.semibold
    var showsAdminChip = false
    var avatarColumnWidth: CGFloat?
    var shrinksHost = true

    public init(
        account: AccountSummary,
        avatarSize: CGFloat,
        nameWeight: Typography.Trait = .semibold,
        showsAdminChip: Bool = false,
        avatarColumnWidth: CGFloat? = nil,
        shrinksHost: Bool = true
    ) {
        self.shrinksHost = shrinksHost
        self.avatarColumnWidth = avatarColumnWidth
        self.showsAdminChip = showsAdminChip
        self.account = account
        self.avatarSize = avatarSize
        self.nameWeight = nameWeight
    }

    public var body: some View {
        HStack(spacing: .space12) {
            AvatarView.person(account.displayName, size: avatarSize)
                .frame(width: avatarColumnWidth)
            VStack(alignment: .leading, spacing: .space2) {
                HStack(spacing: .space4) {
                    Text(account.displayName)
                        .type(.body2(nameWeight), style: .primaryOnSurface)
                        .lineLimit(1)
                    if account.isAdmin {
                        adminBadge
                    }
                }
                if let server = account.serverSubtitle {
                    Text(server)
                        .type(.body3(.regular), style: .secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(shrinksHost ? Metrics.hostMinimumScale : Metrics.fullScale)
                        .truncationMode(.middle)
                }
            }
        }
    }

    @ViewBuilder
    private var adminBadge: some View {
        if showsAdminChip {
            DSChip.admin()
        } else {
            IconKit.shield
                .iconFrame(.iconXSmall)
                .foregroundStyle(Color.accentText)
                .regularSquare(.size20)
                .background(Color.accent.opacity(.opacityWash), in: Circle())
                .accessibilityLabel(L10n.UserManagement.badgeAdmin)
        }
    }
}

public struct ActiveAccountCheck: View {
    let isShown: Bool

    public init(isShown: Bool) {
        self.isShown = isShown
    }

    public var body: some View {
        if isShown {
            IconKit.checkmark
                .iconFrame(.iconXSmall)
                .bold()
                .foregroundStyle(Color.accentText)
                .accessibilityHidden(true)
        }
    }
}

public struct AddAccountRing: View {
    let size: CGFloat

    public init(size: CGFloat) {
        self.size = size
    }

    public var body: some View {
        Circle()
            .strokeBorder(Color.regularChromeTertiary, style: .addAccountRing)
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
    let serverURL = SampleServer.url
    VStack(alignment: .leading, spacing: .space16) {
        HStack {
            AccountIdentity(
                account: AccountSummary(
                    id: "active",
                    username: SampleName.janeDoe,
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
