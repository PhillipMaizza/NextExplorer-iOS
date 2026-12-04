import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    static let rowRadius: CGFloat = .radiusSmall
    static let accountRowHeight: CGFloat = .size48
    static let rowAvatar: CGFloat = 28
    static let addGlyph: CGFloat = .iconXSmall
    static let footerIcon: CGFloat = .iconXSmall
    static let submenuGap: CGFloat = .space4
    static let footerMinimumScale: CGFloat = 0.8
    #if os(macOS)
        static let footerHeight: CGFloat = 30
    #else
        static let footerHeight: CGFloat = .size40
    #endif
}

struct AccountSwitchPanel: View {
    let store: StoreOf<SettingsFeature>
    let width: CGFloat
    let dismissThen: (@escaping () -> Void) -> Void
    let openAccountSettings: () -> Void
    var revealConfirmation: () -> Void = {}
    @State private var addMenuPhase = DisclosureState.collapsed

    var body: some View {
        VStack(alignment: .leading, spacing: .zero) {
            Group {
                AccountPanelHeader(title: L10n.MacSettings.switchAccountHeader)
                ForEach(store.accountRows) { account in
                    AccountSwitchRow(
                        account: account,
                        onSwitch: { dismissThen { store.send(.switchAccountTapped(account.id)) } },
                        onRemove: { confirm(.removeAccountTapped(account)) }
                    )
                }
            }
            .onHoverEnter(collapseAddMenu)
            addAccount
            Group {
                separator
                footer
            }
            .onHoverEnter(collapseAddMenu)
        }
        .padding(.space8)
        .frame(width: width)
        .animation(DSMotion.quickFade, value: addMenuPhase)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L10n.Settings.sectionAccounts)
        .task { store.send(.signInStatusRequested) }
    }

    @ViewBuilder
    private var addAccount: some View {
        #if os(macOS)
            AccountAddRow(menu: addMenuPhase) { addMenuPhase = .expanded }
                .onHoverEnter { addMenuPhase = .expanded }
                .overlay(alignment: .bottomLeading) {
                    if addMenuPhase.isExpanded {
                        addChoices
                            .padding(.space8)
                            .frame(width: AddAccountChoiceList.panelWidth)
                            .background(AccountPanelSurface())
                            .offset(x: width - .space8 + Metrics.submenuGap)
                            .transition(.opacity)
                    }
                }
        #else
            AccountAddRow(menu: addMenuPhase) { addMenuPhase = addMenuPhase.toggled }
            if addMenuPhase.isExpanded {
                addChoices
                    .padding(.leading, Metrics.rowAvatar)
                    .transition(.opacity)
            }
        #endif
    }

    private var addChoices: some View {
        #if os(macOS)
            let showsHeader = true
        #else
            let showsHeader = false
        #endif
        return AddAccountChoiceList(servers: store.accountRows.servers, showsHeader: showsHeader) { serverURL in
            dismissThen { store.send(.addAccountTapped(on: serverURL)) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L10n.MacSettings.addAccountOnHeader)
    }

    private var footer: some View {
        HStack(spacing: .space8) {
            AccountFooterButton(
                icon: IconKit.gearshape,
                title: L10n.MacSettings.accountSettings,
                tone: .neutral
            ) {
                dismissThen(openAccountSettings)
            }
            AccountFooterButton(
                icon: IconKit.signOut,
                title: L10n.Settings.signOutButton,
                tone: .negative
            ) {
                confirm(.signOutButtonTapped)
            }
        }
        .padding(.top, .space4)
    }

    private var separator: some View {
        Rectangle()
            .fill(Color.macLine)
            .frame(height: .borderWidthHairline)
            .padding(.horizontal, .space4)
            .padding(.vertical, .space4)
            .accessibilityHidden(true)
    }

    private func confirm(_ action: SettingsFeature.Action) {
        dismissThen {
            revealConfirmation()
            store.send(action)
        }
    }

    private func collapseAddMenu() {
        #if os(macOS)
            addMenuPhase = .collapsed
        #endif
    }
}

struct AccountPanelSurface: View {
    private enum Shadow {
        static let radius: CGFloat = 30
        static let y: CGFloat = 11
        static let opacity: Double = 0.35
    }

    var body: some View {
        RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous)
            .fill(Color.macRaisedSurface)
            .shadow(color: .black.opacity(Shadow.opacity), radius: Shadow.radius, y: Shadow.y)
    }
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

private struct AccountSwitchRow: View {
    let account: AccountSummary
    let onSwitch: () -> Void
    let onRemove: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button {
            if !account.isActive {
                onSwitch()
            }
        } label: {
            HStack(spacing: .space12) {
                AccountIdentity(account: account, avatarSize: Metrics.rowAvatar)
                Spacer(minLength: .zero)
                ActiveAccountCheck(isShown: account.isActive)
            }
            .padding(.horizontal, .space12)
            .frame(maxWidth: .infinity, minHeight: Metrics.accountRowHeight)
            .background(AccountRowFill(isShown: account.isActive || isHovered))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .contextMenu {
            if !account.isActive {
                Button(L10n.Settings.accountSignOut, role: .destructive, action: onRemove)
            }
        }
        .accessibilityLabel(account.isActive
            ? L10n.Settings.accountActiveLabel(account.displayName, account.serverHost)
            : L10n.Common.pair(account.displayName, account.serverHost))
            .accessibilityAddTraits(account.isActive ? .isSelected : [])
            .accessibilityValue(account.adminBadgeValue)
            .accessibilityAction(named: L10n.Settings.accountSignOut, onRemove)
    }
}

private struct AccountAddRow: View {
    let menu: DisclosureState
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: .space12) {
                Circle()
                    .strokeBorder(Color.macChromeTertiary, style: .addAccountRing)
                    .frame(width: Metrics.rowAvatar, height: Metrics.rowAvatar)
                    .overlay {
                        IconKit.plus
                            .resizable()
                            .scaledToFit()
                            .frame(width: Metrics.addGlyph, height: Metrics.addGlyph)
                            .foregroundStyle(Color.secondaryDS)
                    }
                    .accessibilityHidden(true)
                Text(L10n.MacSettings.addAccount)
                    .type(.body2(.regular))
                    .foregroundStyle(Color.primaryDS)
                Spacer(minLength: .zero)
                menu.disclosureChevron
                    .iconFrame(.iconXSmall)
                    .foregroundStyle(Color.secondaryDS)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, .space12)
            .frame(maxWidth: .infinity, minHeight: Metrics.accountRowHeight)
            .background(AccountRowFill(isShown: menu.isExpanded || isHovered))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(menu.accessibilityTraits)
    }
}

private struct AccountFooterButton: View {
    enum Tone {
        case neutral, negative

        var foreground: Color {
            self == .negative ? .negativeText : .primaryDS
        }

        var fill: Color {
            self == .negative ? Color.negative.opacity(.opacityWash) : .macRow
        }
    }

    let icon: Image
    let title: String
    let tone: Tone
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: .space8) {
                icon
                    .resizable()
                    .scaledToFit()
                    .frame(width: Metrics.footerIcon, height: Metrics.footerIcon)
                    .accessibilityHidden(true)
                Text(title)
                    .type(.body2(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(Metrics.footerMinimumScale)
            }
            .foregroundStyle(tone.foreground)
            .frame(maxWidth: .infinity, minHeight: Metrics.footerHeight)
            .background(tone.fill, in: RoundedRectangle(cornerRadius: Metrics.rowRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct AccountPanelHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .type(.caption(.semibold))
            .foregroundStyle(Color.secondaryDS)
            .padding(.horizontal, .space12)
            .padding(.top, .space8)
            .padding(.bottom, .space4)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct AccountRowFill: View {
    let isShown: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: Metrics.rowRadius, style: .continuous)
            .fill(isShown ? Color.macRow : .clear)
    }
}

@MainActor
private func previewPanel(isAdmin: Bool) -> some View {
    AccountSwitchPanel(
        store: Store(initialState: SettingsFeature.State(
            serverURL: URL(string: "https://nextexplorer.example.com") ?? URL(fileURLWithPath: "/"),
            user: isAdmin ? User.previewAdmin : User.preview
        )) { SettingsFeature() },
        width: 320,
        dismissThen: { $0() },
        openAccountSettings: {}
    )
    .background(AccountPanelSurface())
    .padding(.space32)
    .background(Color.macChrome)
}

#Preview("Account panel") { previewPanel(isAdmin: false) }
#Preview("Account panel, admin") { previewPanel(isAdmin: true) }
