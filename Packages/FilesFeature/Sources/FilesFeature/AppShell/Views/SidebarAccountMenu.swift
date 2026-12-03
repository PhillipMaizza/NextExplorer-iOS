import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

#if os(iOS)
    private enum Metrics {
        static let width: CGFloat = 320
        static let avatarSize: CGFloat = .size32
        static let rowSpacing: CGFloat = .space12
        static let rowPadding: CGFloat = .space8
        static let actionIconSize: CGFloat = .iconSmall
        static let signOutHitSize: CGFloat = .size32
        static let inactiveOpacity: Double = .opacityHalf
        static let hoverOpacity: Double = 0.08
        static let shownOpacity: Double = 1
        static let hiddenOpacity: Double = 0
        static let serverMinimumScale: CGFloat = 0.7
    }

    /// The sidebar's profile header on iPad opens this account popover, so switching, adding
    /// and signing out never needs a trip to Settings. Each account shows who (name) and where
    /// (server) on their own lines, like the Settings rows; the active one is shown in full
    /// strength, the others dimmed, switching on click and offering Sign Out on hover. Only emits `SettingsFeature`
    /// intent; the switch, add and remove work stays upstream.
    struct SidebarAccountMenu<Label: View>: View {
        let store: StoreOf<SettingsFeature>
        /// Change Password opens as a window sheet on the Mac, from whichever section is on screen.
        let onChangePassword: () -> Void
        /// Brings Settings on screen first, for an action whose confirmation lives there (iPad).
        var revealSettings: () -> Void = {}
        @ViewBuilder let label: () -> Label

        @State private var isPresented = false

        var body: some View {
            Button { isPresented.toggle() } label: {
                label()
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.Settings.sectionAccounts)
            // The label is the signed in identity; VoiceOver reads it as the button's value.
            .accessibilityValue(store.activeAccount.displayName)
            .dsPopover(isPresented: $isPresented, arrowEdge: .bottom) {
                AccountPopover(store: store, revealSettings: revealSettings) { action in
                    isPresented = false
                    action()
                }
                onChangePassword: {
                    isPresented = false
                    onChangePassword()
                }
                .task { store.send(.signInStatusRequested) }
            }
        }
    }

    private struct AccountPopover: View {
        let store: StoreOf<SettingsFeature>
        var revealSettings: () -> Void = {}
        /// Closes the popover, then runs the action.
        let dismissThen: (@escaping () -> Void) -> Void
        let onChangePassword: () -> Void
        @State private var addMenuPhase = AddAccountMenuPhase.closed

        var body: some View {
            VStack(alignment: .leading, spacing: .space4) {
                ForEach(store.accountRows) { account in
                    AccountRow(
                        account: account,
                        onSwitch: { dismissThen { store.send(.switchAccountTapped(account.id)) } },
                        onSignOut: {
                            dismissThen {
                                revealSettings()
                                signOut(account)
                            }
                        }
                    )
                }
                Divider()
                    .padding(.vertical, .space4)
                PopoverAddAccountRow(menu: addMenuPhase) {
                    withAnimation(DSMotion.quickFade) { addMenuPhase = addMenuPhase.toggled }
                }
                if addMenuPhase == .open {
                    AddAccountChoiceList(servers: store.accountRows.servers, showsHeader: false) { serverURL in
                        dismissThen { store.send(.addAccountTapped(on: serverURL)) }
                    }
                    .padding(.leading, Metrics.avatarSize)
                    .transition(.opacity)
                }
                if store.shouldShowTwoFactorRow {
                    PopoverActionRow(title: L10n.TwoFactor.navigationTitle, icon: IconKit.shield) {
                        dismissThen {
                            revealSettings()
                            store.send(.twoFactorButtonTapped)
                        }
                    }
                    .accessibilityIdentifier(AccessibilityIdentifiers.Settings.twoFactorRow)
                }
                if store.shouldShowPasswordRow {
                    PopoverActionRow(
                        title: L10n.Settings.rowChangePassword,
                        icon: IconKit.key,
                        action: onChangePassword
                    )
                }
                PopoverActionRow(title: L10n.Settings.signOutButton, icon: IconKit.signOut, tone: .danger) {
                    dismissThen {
                        revealSettings()
                        store.send(.signOutButtonTapped)
                    }
                }
            }
            .padding(.space8)
            .frame(width: Metrics.width)
        }

        /// The active account goes through the full sign out confirmation; another one is only
        /// dropped from this device, as its Settings row does.
        private func signOut(_ account: AccountSummary) {
            if account.isActive {
                store.send(.signOutButtonTapped)
            } else {
                store.send(.removeAccountTapped(account))
            }
        }
    }

    /// One account: avatar, name above server, and Sign Out on hover for an inactive one. The
    /// active account reads as current through its bold name and full strength avatar.
    private struct AccountRow: View {
        let account: AccountSummary
        let onSwitch: () -> Void
        let onSignOut: () -> Void

        private enum FocusTarget: Hashable {
            case row, signOut
        }

        @State private var isHovered = false
        @FocusState private var focusedTarget: FocusTarget?

        /// Sign Out shows while the pointer is over the row or the keyboard is on the row or on the
        /// button itself. Hidden, it is not focusable and not in the accessibility tree: VoiceOver
        /// reaches it through the row's Sign Out action instead.
        private var isSignOutShown: Bool {
            true
        }

        var body: some View {
            HStack(spacing: Metrics.rowSpacing) {
                AvatarView.person(account.displayName, size: Metrics.avatarSize)
                    .opacity(account.isActive ? 1 : Metrics.inactiveOpacity)
                VStack(alignment: .leading, spacing: .space2) {
                    HStack(spacing: .space4) {
                        Text(account.displayName)
                            .type(
                                .body2(account.isActive ? .bold : .regular),
                                style: account.isActive ? .primaryOnSurface : .secondary
                            )
                            .lineLimit(1)
                        if account.isAdmin {
                            IconKit.shield
                                .resizable()
                                .scaledToFit()
                                .frame(width: .iconXSmall, height: .iconXSmall)
                                .foregroundStyle(Color.accent)
                                .accessibilityHidden(true)
                        }
                    }
                    // Shrinks a long host to fit before falling back to truncating it.
                    if let server = account.serverSubtitle {
                        Text(server)
                            .type(.body3(.regular), style: .secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(Metrics.serverMinimumScale)
                            .truncationMode(.middle)
                    }
                }
                Spacer(minLength: 0)
                if !account.isActive {
                    Button(action: onSignOut) {
                        IconKit.signOut
                            .iconFrame(.iconSmall)
                            .foregroundStyle(Color.negativeText)
                            .frame(width: Metrics.signOutHitSize, height: Metrics.signOutHitSize)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .focusable(isSignOutShown)
                    .focused($focusedTarget, equals: .signOut)
                    .opacity(isSignOutShown ? Metrics.shownOpacity : Metrics.hiddenOpacity)
                    .allowsHitTesting(isSignOutShown)
                    .accessibilityHidden(true)
                    .accessibilityLabelWithTooltip(L10n.Settings.accountSignOut)
                }
            }
            .padding(Metrics.rowPadding)
            .background(PopoverHoverFill(isShown: !account.isActive && isHovered))
            .contentShape(Rectangle())
            .onHover { isHovered = $0 }
            .focusable(!account.isActive)
            .focused($focusedTarget, equals: .row)
            .onKeyPress(keys: [.return, .space]) { _ in
                // Return and Space on the focused Sign Out button belong to the button, not to the row.
                guard !account.isActive, focusedTarget != .signOut else { return .ignored }
                onSwitch()
                return .handled
            }
            .onTapGesture {
                if !account.isActive {
                    onSwitch()
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(account.isActive
                ? L10n.Settings.accountActiveLabel(account.displayName, account.serverHost)
                : L10n.Common.pair(account.displayName, account.serverHost))
                .accessibilityAddTraits(account.isActive ? .isSelected : .isButton)
                .accessibilityValue(account.isAdmin ? L10n.UserManagement.badgeAdmin : "")
                // The tap gesture is pointer only; VoiceOver's press switches like a click does.
                .accessibilityAction {
                    if !account.isActive {
                        onSwitch()
                    }
                }
                .accessibilityAction(named: L10n.Settings.accountSignOut, onSignOut)
        }
    }

    /// An icon and title row in the popover's action list, highlighted on hover.
    private struct PopoverActionRow: View {
        enum Tone {
            case neutral, accent, danger

            var textStyle: Typography.TextStyle {
                switch self {
                case .neutral: .primaryOnSurface
                case .accent: .link
                case .danger: .error
                }
            }

            var trait: Typography.Trait {
                self == .danger ? .semibold : .regular
            }

            var iconColor: Color {
                switch self {
                case .neutral: .secondaryDS
                case .accent: .accentText
                case .danger: .negativeText
                }
            }
        }

        let title: String
        let icon: Image
        var tone: Tone = .neutral
        let action: () -> Void

        @State private var isHovered = false

        var body: some View {
            Button(action: action) {
                PopoverActionLabel(title: title, icon: icon, tone: tone, isHovered: isHovered)
            }
            .buttonStyle(.plain)
            .onHover { isHovered = $0 }
        }
    }

    private struct PopoverAddAccountRow: View {
        let menu: AddAccountMenuPhase
        let action: () -> Void

        @State private var isHovered = false

        var body: some View {
            Button(action: action) {
                PopoverActionLabel(
                    title: L10n.Settings.addAccount,
                    icon: IconKit.plus,
                    tone: .accent,
                    isHovered: isHovered,
                    trailing: menu.disclosureChevron
                )
            }
            .buttonStyle(.plain)
            .onHover { isHovered = $0 }
            .accessibilityAddTraits(menu.accessibilityTraits)
        }
    }

    private struct PopoverActionLabel: View {
        let title: String
        let icon: Image
        let tone: PopoverActionRow.Tone
        let isHovered: Bool
        var trailing: Image?

        var body: some View {
            HStack(spacing: Metrics.rowSpacing) {
                icon
                    .resizable()
                    .scaledToFit()
                    .frame(width: Metrics.actionIconSize, height: Metrics.actionIconSize)
                    .frame(width: Metrics.avatarSize)
                Text(title).type(.body2(tone.trait), style: tone.textStyle)
                Spacer(minLength: 0)
                if let trailing {
                    trailing
                        .iconFrame(.iconXSmall)
                        .foregroundStyle(Color.secondaryDS)
                        .accessibilityHidden(true)
                }
            }
            .foregroundStyle(tone.iconColor)
            .padding(.horizontal, Metrics.rowPadding)
            .padding(.vertical, .space8)
            .background(PopoverHoverFill(isShown: isHovered))
            .contentShape(Rectangle())
        }
    }

    private struct PopoverHoverFill: View {
        let isShown: Bool

        var body: some View {
            RoundedRectangle(cornerRadius: .radiusSmall, style: .continuous)
                .fill(isShown ? Color.primaryDS.opacity(Metrics.hoverOpacity) : Color.clear)
        }
    }

    #Preview("Account popover") {
        AccountPopover(
            store: Store(
                initialState: SettingsFeature.State(
                    serverURL: URL(string: "https://nextexplorer.example.com") ?? URL(fileURLWithPath: "/"),
                    user: User.preview
                )
            ) { SettingsFeature() },
            dismissThen: { $0() },
            onChangePassword: {}
        )
    }

    private enum PreviewFixture {
        static let serverURL = URL(string: "https://nextexplorer.example.com") ?? URL(fileURLWithPath: "/")
        static let inactive = AccountSummary(
            id: "preview-inactive",
            username: "Sam Rivers",
            serverURL: serverURL,
            isActive: false
        )
        static let active = AccountSummary(
            id: "preview-active",
            username: "Jane Doe",
            serverURL: serverURL,
            isActive: true
        )
    }

    #Preview("Account rows") {
        VStack {
            AccountRow(account: PreviewFixture.inactive, onSwitch: {}, onSignOut: {})
            AccountRow(account: PreviewFixture.active, onSwitch: {}, onSignOut: {})
        }
        .padding(.space8)
        .frame(width: Metrics.width)
    }
#endif
