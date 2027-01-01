import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSettings
import Localization
import SampleData
import SwiftUI

private enum Metrics {
    static let rowRadius: CGFloat = .radiusSmall
    static let accountRowHeight: CGFloat = .size48
    static let rowAvatar: CGFloat = 28
    static let submenuGap: CGFloat = .space4
    static let footerMinimumScale: CGFloat = 0.8
    #if os(macOS)
        static let footerHeight: CGFloat = .size36
        static let footerDividerHeight: CGFloat = .size20
    #else
        static let footerHeight: CGFloat = .size44
        static let footerDividerHeight: CGFloat = .size24
    #endif
}

struct AccountSwitchPanel: View {
    let store: StoreOf<SettingsFeature>
    let width: CGFloat
    let dismissThen: (@escaping () -> Void) -> Void
    let openAccountSettings: () -> Void
    var revealConfirmation: () -> Void = {}

    private var isAddPageShown: Bool {
        store.account.accountPanel == .addAccount
    }

    var body: some View {
        content
            .frame(width: width)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(L10n.Settings.sectionAccounts)
            .task { store.send(.security(.signInStatusRequested)) }
    }

    private var content: some View {
        #if os(macOS)
            mainPage
                .padding(.space12)
                .animation(DSMotion.quickFade, value: store.account.accountPanel)
        #else
            ZStack(alignment: .topLeading) {
                if isAddPageShown {
                    addPage
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                } else {
                    mainPage
                        .transition(.move(edge: .leading).combined(with: .opacity))
                }
            }
            .padding(.space12)
            .clipShape(Rectangle())
            .animation(DSMotion.pageTransition, value: store.account.accountPanel)
        #endif
    }

    private var mainPage: some View {
        VStack(alignment: .leading, spacing: .space4) {
            Group {
                AccountPanelHeader(title: L10n.MacSettings.switchAccountHeader)
                ForEach(store.accountRows) { account in
                    AccountSwitchRow(
                        account: account,
                        onSwitch: { dismissThen { store.send(.account(.switchAccountButtonTapped(account.id))) } },
                        onRemove: { confirm(.account(.removeAccountButtonTapped(account))) }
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
    }

    private var addAccount: some View {
        #if os(macOS)
            AccountAddRow(isShown: isAddPageShown) { store.send(.account(.accountPanelChanged(.addAccount))) }
                .onHoverEnter { store.send(.account(.accountPanelChanged(.addAccount))) }
                .overlay(alignment: .bottomLeading) {
                    if isAddPageShown {
                        addChoices
                            .padding(.space8)
                            .frame(width: AddAccountChoiceList.panelWidth)
                            .background(AccountPanelSurface())
                            .offset(x: width - .space12 + Metrics.submenuGap)
                            .transition(.opacity)
                    }
                }
        #else
            AccountAddRow(isShown: false) { store.send(.account(.accountPanelChanged(.addAccount))) }
        #endif
    }

    #if os(iOS)
        private var addPage: some View {
            VStack(alignment: .leading, spacing: .space4) {
                Button { store.send(.account(.accountPanelChanged(.accounts))) } label: {
                    HStack(spacing: .space8) {
                        IconKit.back
                            .iconFrame(.iconXSmall)
                            .accessibilityHidden(true)
                        Text(L10n.MacSettings.addAccount)
                            .type(.body2(.semibold))
                    }
                    .foregroundStyle(Color.primaryDS)
                    .padding(.horizontal, .space12)
                    .frame(maxWidth: .infinity, minHeight: Metrics.footerHeight, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.Common.back)
                addChoices
            }
        }
    #endif

    private var addChoices: some View {
        #if os(macOS)
            let showsHeader = true
        #else
            let showsHeader = false
        #endif
        return AddAccountChoiceList(servers: store.accountRows.servers, showsHeader: showsHeader) { serverURL in
            dismissThen { store.send(.account(.addAccountButtonTapped(on: serverURL))) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L10n.MacSettings.addAccountOnHeader)
    }

    private var footer: some View {
        HStack(spacing: .zero) {
            AccountFooterButton(
                title: L10n.MacSettings.accountSettings,
                tone: .neutral
            ) {
                dismissThen(openAccountSettings)
            }
            PanelDivider(axis: .vertical)
                .frame(height: Metrics.footerDividerHeight)
            AccountFooterButton(
                title: L10n.Settings.signOutButton,
                tone: .negative
            ) {
                confirm(.account(.signOutButtonTapped))
            }
        }
    }

    private var separator: some View {
        PanelDivider(axis: .horizontal)
            .padding(.horizontal, .space4)
            .padding(.vertical, .space4)
    }

    private func confirm(_ action: SettingsFeature.Action) {
        dismissThen {
            revealConfirmation()
            store.send(action)
        }
    }

    private func collapseAddMenu() {
        #if os(macOS)
            if isAddPageShown {
                store.send(.account(.accountPanelChanged(.accounts)))
            }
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
            .fill(Color.regularRaisedSurface)
            .shadow(color: .black.opacity(Shadow.opacity), radius: Shadow.radius, y: Shadow.y)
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
                AccountIdentity(account: account, avatarSize: Metrics.rowAvatar, showsAdminChip: true)
                Spacer(minLength: .zero)
                ActiveAccountCheck(isShown: account.isActive)
            }
            .padding(.horizontal, .space12)
            .padding(.vertical, .space8)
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
        .accessibilityLabel(
            account.isActive
                ? L10n.Settings.accountActiveLabel(account.displayName, account.serverHost)
                : L10n.Common.pair(account.displayName, account.serverHost)
        )
        .accessibilityAddTraits(account.isActive ? .isSelected : [])
        .accessibilityValue(account.adminBadgeValue)
        .accessibilityAction(named: L10n.Settings.accountSignOut, onRemove)
    }
}

private struct AccountAddRow: View {
    let isShown: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: .space12) {
                AddAccountRing(size: Metrics.rowAvatar)
                Text(L10n.MacSettings.addAccount)
                    .type(.body2(.regular))
                    .foregroundStyle(Color.primaryDS)
                Spacer(minLength: .zero)
                IconKit.chevronRight
                    .iconFrame(.iconXSmall)
                    .foregroundStyle(Color.secondaryDS)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, .space12)
            .frame(maxWidth: .infinity, minHeight: Metrics.accountRowHeight)
            .background(AccountRowFill(isShown: isShown || isHovered))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

private struct AccountFooterButton: View {
    enum Tone {
        case neutral, negative

        var foreground: Color {
            self == .negative ? .negativeText : .primaryDS
        }
    }

    let title: String
    let tone: Tone
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .type(.body2(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(Metrics.footerMinimumScale)
                .foregroundStyle(tone.foreground)
                .frame(maxWidth: .infinity, minHeight: Metrics.footerHeight)
                .background(AccountRowFill(isShown: isHovered))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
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

private struct PanelDivider: View {
    let axis: Axis

    var body: some View {
        #if os(macOS)
            Divider()
        #else
            Rectangle()
                .fill(Color.regularLine)
                .frame(
                    width: axis == .vertical ? .borderWidthHairline : nil,
                    height: axis == .horizontal ? .borderWidthHairline : nil
                )
                .accessibilityHidden(true)
        #endif
    }
}

private struct AccountRowFill: View {
    let isShown: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: Metrics.rowRadius, style: .continuous)
            .fill(isShown ? Color.regularRow : .clear)
    }
}

@MainActor
private func previewPanel(isAdmin: Bool) -> some View {
    AccountSwitchPanel(
        store: Store(initialState: SettingsFeature.State(
            serverURL: SampleServer.url,
            user: isAdmin ? User.previewAdmin : User.preview
        )) { SettingsFeature() },
        width: 320,
        dismissThen: { $0() },
        openAccountSettings: {}
    )
    .background(AccountPanelSurface())
    .padding(.space32)
    .background(Color.regularChrome)
}

#Preview("Account panel") { previewPanel(isAdmin: false) }
#Preview("Account panel, admin") { previewPanel(isAdmin: true) }
