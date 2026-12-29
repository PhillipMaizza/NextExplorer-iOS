#if os(iOS)
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    private enum Constants {
        static let avatarSize: CGFloat = .size44
        static let badgeSize: CGFloat = .size20
        static let badgeIconSize: CGFloat = .size12
        static let badgeOffset: CGFloat = .space8 + .space2
        static let ringPadding: CGFloat = -.borderWidthStrong * 2
    }

    struct LockBadge: View {
        let size: CGFloat
        let iconSize: CGFloat
        var ring: Color = .regularCard

        var body: some View {
            IconKit.lock
                .resizable()
                .scaledToFit()
                .bold()
                .frame(width: iconSize, height: iconSize)
                .foregroundStyle(Color.onAccent)
                .frame(width: size, height: size)
                .background(Circle().fill(Color.accent))
                .background(Circle().fill(ring).padding(Constants.ringPadding))
                .accessibilityHidden(true)
        }
    }

    struct LockAccountAvatar: View {
        let account: AccountSummary
        var ring: Color = .regularCard

        var body: some View {
            AvatarView.person(account.displayName, size: Constants.avatarSize)
                .overlay(alignment: .bottomTrailing) {
                    if account.isLocked {
                        LockBadge(size: Constants.badgeSize, iconSize: Constants.badgeIconSize, ring: ring)
                            .offset(x: Constants.badgeOffset, y: Constants.badgeOffset)
                    }
                }
        }
    }

    extension View {
        func lockAccountAccessibility(_ account: AccountSummary, isCurrent: Bool) -> some View {
            accessibilityElement(children: .ignore)
                .accessibilityLabel(account.displayName)
                .accessibilityValue(
                    account.isLocked
                        ? [account.serverHost, L10n.Lock.status].formatted(.list(type: .and, width: .narrow))
                        : account.serverHost
                )
                .accessibilityAddTraits(isCurrent ? .isSelected : [])
        }
    }

    #Preview("Locked and unlocked") {
        let locked = LockFeature.State.preview(authMode: .local).account
        var unlocked = locked
        unlocked.username = "sam"
        unlocked.isLocked = false
        return HStack(spacing: .space24) {
            LockAccountAvatar(account: locked)
            LockAccountAvatar(account: unlocked)
            LockBadge(size: .size32, iconSize: .size12)
        }
        .padding(.space24)
        .background(Color.regularCard)
    }

    #Preview("On chrome, dark") {
        LockAccountAvatar(account: LockFeature.State.preview(authMode: .local).account, ring: .regularChrome)
            .padding(.space24)
            .background(Color.regularChrome)
            .environment(\.colorScheme, .dark)
    }
#endif
