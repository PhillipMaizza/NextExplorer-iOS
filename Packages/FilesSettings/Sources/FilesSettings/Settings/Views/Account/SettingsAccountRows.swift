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
    static let countBadgeSize: CGFloat = .size16
    static let badgeTextScale: CGFloat = 0.7
    static let stackRing: CGFloat = .size2
    static let rowSpacing: CGFloat = .space12
    static let gearSize: CGFloat = .size32
    static let gearGlyph: CGFloat = .size16
}

struct AccountHeroRow: View {
    let account: AccountSummary
    let badge: AccountBadge?
    let disclosure: AccountsDisclosure?
    var isSwitching = false
    let onToggle: () -> Void
    let onServer: () -> Void
    let showsOlderServerDot: Bool

    var body: some View {
        HStack(spacing: Constants.rowSpacing) {
            identity
            Button(action: onServer) {
                IconKit.gearshape
                    .resizable()
                    .scaledToFit()
                    .frame(width: Constants.gearGlyph, height: Constants.gearGlyph)
                    .foregroundStyle(Color.primaryDS)
                    .frame(width: Constants.gearSize, height: Constants.gearSize)
                    .background(Color.buttonFill, in: Circle())
                    .overlay(alignment: .topTrailing) {
                        if showsOlderServerDot {
                            NewFilesDot()
                        }
                    }
                    .dsMinimumHitTarget()
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.Settings.rowServer)
            .accessibilityIdentifier(AccessibilityIdentifiers.Settings.serverButton)
            if isSwitching {
                DSSpinner(size: .small)
            } else if let disclosure {
                DisclosureChevron(isExpanded: disclosure == .expanded)
                    .onTapGesture(perform: onToggle)
                    .accessibilityHidden(true)
            }
        }
        .transaction { $0.animation = nil }
        .listRowSeparator(.hidden)
    }

    private var disclosureValue: String {
        let state = disclosure == .expanded ? L10n.Common.expanded : L10n.Common.collapsed
        return account.adminBadgeValue.isEmpty ? state : L10n.Common.pair(account.adminBadgeValue, state)
    }

    @ViewBuilder
    private var identity: some View {
        let content = HStack(spacing: .zero) {
            AccountIdentity(account: account, avatarSize: Constants.avatarSize, nameWeight: .bold, shrinksHost: false)
            Spacer(minLength: .zero)
        }
        .overlay(alignment: .bottomLeading) {
            if let badge {
                AccountBadgeView(badge: badge, isShown: disclosure != .expanded)
                    .offset(y: Constants.stackRing)
                    .accessibilityHidden(true)
            }
        }
        if disclosure != nil {
            Button(action: onToggle) { content.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityIdentifier(AccessibilityIdentifiers.Settings.accountsDisclosure)
                .accessibilityLabel(L10n.Settings.accountActiveLabel(account.displayName, account.serverHost))
                .accessibilityValue(disclosureValue)
        } else {
            content
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier(AccessibilityIdentifiers.Settings.activeAccount)
                .accessibilityLabel(L10n.Settings.accountActiveLabel(account.displayName, account.serverHost))
                .accessibilityValue(account.adminBadgeValue)
        }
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
            Spacer(minLength: .zero)
            Button(L10n.Settings.switchAccountButton, action: onSwitch)
                .type(.body3(.semibold), style: .link)
                .buttonStyle(.plain)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onSwitch)
        .contextMenu {
            Button(L10n.Settings.accountSignOut, role: .destructive, action: onRemove)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.Common.pair(account.displayName, account.serverHost))
        .accessibilityValue(account.adminBadgeValue)
        .accessibilityHint(L10n.Settings.switchAccountButton)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, onSwitch)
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
    let isShown: Bool

    private var width: CGFloat {
        switch badge {
        case .account: Constants.badgeSize
        case .others: Constants.countBadgeSize
        }
    }

    var body: some View {
        Group {
            switch badge {
            case let .account(account):
                AvatarView.person(account.displayName, size: width)
                    .overlay(Circle().stroke(Color.backgroundSecondary, lineWidth: Constants.stackRing))
            case let .others(count):
                Text(L10n.Settings.moreAccountsBadge(count))
                    .type(.caption(.bold), style: .custom(Color.backgroundPrimary))
                    .scaleEffect(Constants.badgeTextScale)
                    .frame(minWidth: width, minHeight: width)
                    .background {
                        Capsule().fill(Color.backgroundSecondary)
                        Capsule().fill(Color.primaryDS)
                    }
                    .overlay(Capsule().stroke(Color.backgroundSecondary, lineWidth: Constants.stackRing))
            }
        }
        .scaleEffect(isShown ? 1 : .zero)
        .opacity(isShown ? 1 : 0)
        .animation(DSMotion.listDiff, value: isShown)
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
