import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

private enum Metrics {
    static let avatarSize: CGFloat = .size40
    static let rowSpacing: CGFloat = .space12
    static let emailMinimumScale: CGFloat = 0.7
}

/// One row in the admin user list: avatar, name (+ admin mark) and email.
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

            DSChevron()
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
            .padding(.space4)
            .background(Circle().fill(Color.accent.opacity(.opacityWash)))
            .accessibilityLabel(L10n.UserManagement.badgeAdmin)
    }
}

#Preview {
    VStack {
        ForEach(User.previewManagedUsers) { UserRow(user: $0) }
    }
    .padding()
}
