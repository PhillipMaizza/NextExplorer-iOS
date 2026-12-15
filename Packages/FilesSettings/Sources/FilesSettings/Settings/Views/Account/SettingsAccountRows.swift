import CoreModels
import DesignSystem
import FilesSupport
import Localization
import NXTSwiftUI
import SampleData
import SwiftUI

private enum Constants {
    static let avatarSize: CGFloat = .size48
    static let otherAvatarSize: CGFloat = .size40
    static let badgeSize: CGFloat = .size20
    static let badgeReach: CGFloat = .size4
    static let rowLeadingInset: CGFloat = .size20
    static let expandedRowPadding: CGFloat = .space12
    static let badgeTextScale: CGFloat = 0.85
    static let stackRing: CGFloat = .size2
    static let rowSpacing: CGFloat = .space12
    static let gearSize: CGFloat = .size32
    static let gearGlyph: CGFloat = .size16
    static let chevronTurn: Double = 90
}

struct AccountHeroRow: View {
    let account: AccountSummary
    let badge: AccountBadge?
    let disclosure: AccountsDisclosure?
    let onToggle: () -> Void
    let onServer: () -> Void
    let showsOlderServerDot: Bool

    var body: some View {
        HStack(spacing: Constants.rowSpacing) {
            identity
            Button(action: onServer) {
                IconKit.tabSettings
                    .resizable()
                    .scaledToFit()
                    .frame(width: Constants.gearGlyph, height: Constants.gearGlyph)
                    .foregroundStyle(Color.primaryDS)
                    .frame(width: Constants.gearSize, height: Constants.gearSize)
                    .background {
                        Circle()
                            .fill(Color.backgroundSecondary)
                            .overlay(Circle().strokeBorder(
                                Color.secondaryDS.opacity(.opacityTint),
                                lineWidth: .borderWidthHairline
                            ))
                            .elevation(.level4)
                    }
                    .overlay(alignment: .topTrailing) {
                        if showsOlderServerDot {
                            NewFilesDot()
                        }
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.Settings.rowServer)
            .accessibilityIdentifier(AccessibilityIdentifiers.Settings.serverButton)
            if let disclosure {
                DisclosureChevron(isExpanded: disclosure == .expanded)
                    .onTapGesture(perform: onToggle)
                    .accessibilityHidden(true)
            }
        }
        .transaction { $0.animation = nil }
        .listRowSeparator(.hidden)
    }

    @ViewBuilder
    private var identity: some View {
        let content = HStack(spacing: .zero) {
            AccountIdentity(account: account, avatarSize: Constants.avatarSize, nameWeight: .bold, shrinksHost: false)
            Spacer(minLength: .zero)
        }
        .overlay(alignment: .bottomLeading) {
            if let badge {
                AccountBadgeView(badge: badge)
                    .offset(y: Constants.stackRing)
                    .accessibilityHidden(true)
            }
        }
        if disclosure != nil {
            Button(action: onToggle) { content.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityIdentifier(AccessibilityIdentifiers.Settings.accountsDisclosure)
                .accessibilityLabel(L10n.Settings.accountActiveLabel(account.displayName, account.serverHost))
                .accessibilityValue(account.adminBadgeValue)
        } else {
            content
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier(AccessibilityIdentifiers.Settings.activeAccount)
                .accessibilityLabel(L10n.Settings.accountActiveLabel(account.displayName, account.serverHost))
                .accessibilityValue(account.adminBadgeValue)
        }
    }
}

struct DisclosureChevron: View {
    let isExpanded: Bool
    @Environment(\.layoutDirection) private var layoutDirection

    private var expandedAngle: Angle {
        .degrees(layoutDirection == .rightToLeft ? -Constants.chevronTurn : Constants.chevronTurn)
    }

    var body: some View {
        IconKit.chevronRight
            .iconFrame(.iconXSmall)
            .foregroundStyle(Color.secondaryDS)
            .rotationEffect(isExpanded ? expandedAngle : .zero)
            .animation(DSMotion.listDiff, value: isExpanded)
    }
}

struct OtherAccountRow: View {
    let account: AccountSummary
    let onSwitch: () -> Void
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: Constants.rowSpacing) {
            AccountIdentity(
                account: account,
                avatarSize: Constants.otherAvatarSize,
                avatarColumnWidth: Constants.avatarSize
            )
            .accessibilityElement(children: .combine)
            .accessibilityLabel(L10n.Common.pair(account.displayName, account.serverHost))
            .accessibilityValue(account.adminBadgeValue)
            Spacer(minLength: .zero)
            Button(L10n.Settings.switchAccountButton, action: onSwitch)
                .type(.body3(.semibold), style: .primaryOnSurface)
                .padding(.horizontal, .space16)
                .padding(.vertical, .space8)
                .overlay(Capsule().stroke(Color.secondaryDS, lineWidth: .borderWidthHairline))
                .buttonStyle(.plain)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onSwitch)
        .contextMenu {
            Button(L10n.Settings.accountSignOut, role: .destructive, action: onRemove)
        }
        .accessibilityAction(named: L10n.Settings.accountSignOut, onRemove)
        .expandedAccountRow()
    }
}

struct AddAccountRow: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Constants.rowSpacing) {
                IconKit.plus
                    .iconFrame(.iconSmall)
                    .foregroundStyle(Color.accentText)
                    .frame(width: Constants.avatarSize)
                    .accessibilityHidden(true)
                Text(L10n.Settings.addAccount)
                    .type(.body2(.semibold), style: .link)
                Spacer(minLength: .zero)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .expandedAccountRow()
    }
}

struct AccountBadgeView: View {
    let badge: AccountBadge
    @Environment(\.colorScheme) private var colorScheme

    private var width: CGFloat {
        Constants.badgeSize
    }

    var body: some View {
        Group {
            switch badge {
            case let .account(account):
                AvatarView.person(account.displayName, size: Constants.badgeSize)
                    .overlay(Circle().stroke(Color.backgroundSecondary, lineWidth: Constants.stackRing))
            case let .others(count):
                Text(L10n.Settings.moreAccountsBadge(count))
                    .type(.caption(.bold), style: .custom(Color.backgroundPrimary))
                    .scaleEffect(Constants.badgeTextScale)
                    .frame(minWidth: Constants.badgeSize, minHeight: Constants.badgeSize)
                    .background {
                        Capsule().fill(Color.backgroundSecondary)
                        Capsule().fill(colorScheme == .dark ? Color.primaryDS : Color.tertiaryDS)
                    }
                    .overlay(Capsule().stroke(Color.backgroundSecondary, lineWidth: Constants.stackRing))
            }
        }
        .offset(x: Constants.avatarSize - width + Constants.badgeReach)
    }
}

private extension View {
    func expandedAccountRow() -> some View {
        padding(.vertical, Constants.expandedRowPadding)
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(Color.secondaryDS.opacity(.opacityWash))
                    .frame(height: .borderWidthHairline)
                    .padding(.leading, Constants.avatarSize + Constants.rowSpacing)
            }
            .listRowInsets(EdgeInsets(
                top: 0,
                leading: Constants.rowLeadingInset,
                bottom: 0,
                trailing: Constants.rowLeadingInset
            ))
            .listRowSeparator(.hidden)
    }
}

@MainActor
private func previewAccount(_ name: String, isActive: Bool = false) -> AccountSummary {
    AccountSummary(id: name, username: name, serverURL: SampleServer.url, isActive: isActive, isAdmin: isActive)
}

#Preview("Account rows") {
    List {
        AccountHeroRow(
            account: previewAccount(SampleName.janeDoe, isActive: true),
            badge: .others(2),
            disclosure: .expanded,
            onToggle: {},
            onServer: {},
            showsOlderServerDot: false
        )
        OtherAccountRow(account: previewAccount("Sam Rivers"), onSwitch: {}, onRemove: {})
        AddAccountRow {}
    }
}

#Preview("Account rows, dark") {
    List {
        AccountHeroRow(
            account: previewAccount(SampleName.janeDoe, isActive: true),
            badge: .account(previewAccount("Sam Rivers")),
            disclosure: .collapsed,
            onToggle: {},
            onServer: {},
            showsOlderServerDot: true
        )
    }
    .preferredColorScheme(.dark)
}
