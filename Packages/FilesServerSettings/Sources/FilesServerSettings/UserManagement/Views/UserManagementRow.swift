import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

private enum Metrics {
    static let avatarSize: CGFloat = .size40
    static let rowSpacing: CGFloat = .space12
    static let authIconSize: CGFloat = .iconXSmall
    static let authIconChipSize: CGFloat = .size24
    static let emailMinimumScale: CGFloat = 0.7
}

/// One row in the admin user list: avatar, name (+ admin pill), email, and the sign in method
/// chips.
struct UserRow: View {
    let user: User

    var body: some View {
        HStack(spacing: Metrics.rowSpacing) {
            AvatarView.person(user.displayLabel, size: Metrics.avatarSize)

            VStack(alignment: .leading, spacing: .space2) {
                HStack(spacing: .space8) {
                    Text(user.displayLabel)
                        .type(.body2(.semibold), style: .primaryOnSurface)
                        .lineLimit(1)
                    if user.isAdmin {
                        AdminTag()
                    }
                }
                if let email = user.email {
                    Text(email).type(.body3(.regular), style: .secondary).lineLimit(1)
                        .minimumScaleFactor(Metrics.emailMinimumScale).truncationMode(.middle)
                }
            }

            Spacer(minLength: .space8)

            AuthMethodChips(methods: user.authMethods)

            IconKit.chevronRight
                .resizable().scaledToFit()
                .foregroundStyle(Color.tertiaryDS)
                .frame(width: Metrics.authIconSize, height: Metrics.authIconSize)
        }
        .padding(.vertical, .space4)
        .contentShape(Rectangle())
    }
}

/// The accent shield the Settings account row uses for an administrator.
struct AdminTag: View {
    var body: some View {
        IconKit.shield
            .iconFrame(.iconXSmall)
            .foregroundStyle(Color.accentText)
            .accessibilityLabel(L10n.UserManagement.badgeAdmin)
    }
}

/// Overlapping circular chips, one per sign in method: key for a local password, cloud for
/// SSO. Mirrors the web list's login type cluster.
struct AuthMethodChips: View {
    let methods: [AuthMethod]

    var body: some View {
        HStack(spacing: -Metrics.authIconSize / 2) {
            ForEach(Array(methods.enumerated()), id: \.offset) { _, method in
                (method.isPassword ? IconKit.key : IconKit.singleSignOn)
                    .resizable().scaledToFit()
                    .foregroundStyle(Color.secondaryDS)
                    .frame(width: Metrics.authIconSize, height: Metrics.authIconSize)
                    .frame(width: Metrics.authIconChipSize, height: Metrics.authIconChipSize)
                    .background(Circle().fill(Color.backgroundPrimary))
                    .overlay(Circle().strokeBorder(Color.backgroundSecondary, lineWidth: 2))
            }
        }
    }
}
