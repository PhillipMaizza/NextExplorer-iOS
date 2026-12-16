import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Constants {
    static let lockMarkSize: CGFloat = .iconXSmall
    static let chipIconSize: CGFloat = .iconXSmall
    static let accountAvatarSize: CGFloat = .size32
    static let accountRowHeight: CGFloat = .size48
    static let lockBadgeSize: CGFloat = .size24
    static let lockBadgeFillOpacity: Double = 0.18
}

struct MacLockView<Actions: View>: View {
    let store: StoreOf<LockFeature>
    @ViewBuilder let actions: () -> Actions

    #if os(iOS)
        @State private var width = LoginWidth.roomForSidebar
    #endif

    var body: some View {
        MacLoginShell(cardKeyboard: .staysPut) {
            sidebar
        } content: {
            if !store.shouldUnlockWithSSO {
                inlineSignIn
            } else {
                lockedSummary
            }
        }
        .task(id: store.account.id) { store.send(.inlineSignInStarted) }
        .onChange(of: store.isSignInHandoffReady) { _, isReady in
            if isReady {
                store.send(.signInSheetDismissed)
            }
        }
        .coordinateSpace(.named(LoginCoordinateSpace.root))
        .overlayPreferenceValue(LoginFloodSeedKey.self) { seed in
            if let seed {
                LoginFloodCircle(seed: seed)
            }
        }
        #if os(iOS)
        .tracksLoginWidth($width)
        #endif
    }

    private var inlineSignIn: some View {
        GeometryReader { proxy in
            ScrollView {
                inlineSignInColumn
                    .frame(minHeight: proxy.size.height)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
        }
        .macLoginColumn()
    }

    private var inlineSignInColumn: some View {
        VStack(spacing: .space16) {
            Spacer(minLength: .zero)
            if let signIn = store.scope(state: \.signIn, action: \.signIn.presented) {
                LoginFormView(
                    store: signIn,
                    shouldAutoFocus: true,
                    locked: locked
                )
            } else {
                LockSignInHeader(locked: locked)
                    .padding(.top, .space32)
            }
            Spacer(minLength: .zero)
            if let problem = store.problem {
                DSNote(problem.message(account: store.account), kind: .error)
                    .accessibilityIdentifier(AccessibilityIdentifiers.Lock.problem)
            }
            DSButton(L10n.Settings.signOutButton, style: .ghost) {
                store.send(.signOutButtonTapped)
            }
            .accessibilityIdentifier(AccessibilityIdentifiers.Lock.signOutButton)
            .disabled(store.isBusy)
            .padding(.bottom, .space24)
        }
    }

    private var locked: LockedSignIn {
        LockedSignIn(account: store.account) { store.send(.changeServerButtonTapped) }
    }

    private var lockedSummary: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: .space24) {
                hostChip
                VStack(alignment: .leading, spacing: .space8) {
                    Text(L10n.Lock.title)
                        .type(.headline1)
                        .accessibilityAddTraits(.isHeader)
                    Text(L10n.Lock.subtitle)
                        .type(.body1(.regular), style: .secondary)
                }
                LockAccountCard(account: store.account)
                if let problem = store.problem {
                    DSNote(problem.message(account: store.account), kind: .error)
                        .accessibilityIdentifier(AccessibilityIdentifiers.Lock.problem)
                }
                actions()
            }
            .padding(.vertical, .space40)
            .containerRelativeFrame(.vertical, alignment: .center)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        .macLoginColumn()
    }

    @ViewBuilder
    private var sidebar: some View {
        #if os(iOS)
            switch width {
            case .roomForSidebar: sidebarFrame
            case .narrow:
                LockRail(
                    accounts: store.listedAccounts,
                    currentAccountID: store.account.id,
                    isBusy: store.isBusy,
                    onAccountTapped: { store.send(.accountButtonTapped($0)) },
                    onAddAccountTapped: { store.send(.addAccountButtonTapped(on: $0)) }
                )
            }
        #else
            sidebarFrame
        #endif
    }

    private var sidebarFrame: some View {
        MacLoginSidebarFrame {
            LoginStepRow(title: L10n.Lock.status, state: .current) {
                IconKit.lock
                    .resizable()
                    .scaledToFit()
                    .bold()
                    .frame(width: Constants.lockMarkSize, height: Constants.lockMarkSize)
                    .foregroundStyle(Color.onAccent)
            }
        } footer: {
            accountList
        }
    }

    @ViewBuilder
    private var accountList: some View {
        let accounts = store.listedAccounts
        VStack(alignment: .leading, spacing: .space4) {
            Text(L10n.Settings.sectionAccounts)
                .type(.caption(.semibold))
                .foregroundStyle(Color.regularChromeSecondary)
                .padding(.horizontal, .space12)
                .padding(.bottom, .space4)
                .accessibilityAddTraits(.isHeader)
            ForEach(accounts) { account in
                MacLockAccountRow(
                    account: account,
                    isCurrent: account.id == store.account.id,
                    isHovered: store.hovered == .account(account.id),
                    onHover: { store.send(.hoverChanged($0 ? .account(account.id) : nil)) }
                ) {
                    store.send(.accountButtonTapped(account.id))
                }
            }
            AddAccountChooser(servers: accounts.servers, arrowEdge: .leading) {
                store.send(.addAccountButtonTapped(on: $0))
            } label: {
                MacLockAddAccountLabel(isHovered: store.hovered == .addAccount) {
                    store.send(.hoverChanged($0 ? .addAccount : nil))
                }
            }
            .buttonStyle(.plain)
        }
        .disabled(store.isBusy)
    }

    private var hostChip: some View {
        HStack(spacing: .space8) {
            IconKit.lock
                .resizable()
                .scaledToFit()
                .frame(width: Constants.chipIconSize, height: Constants.chipIconSize)
                .accessibilityHidden(true)
            Text(store.account.serverHost)
                .type(.body3(.semibold))
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(.horizontal, .space12)
        .lockMinHeight(.size32)
        .background(Capsule().fill(Color.regularRow))
    }
}

private struct MacLockAccountRow: View {
    let account: AccountSummary
    let isCurrent: Bool
    let isHovered: Bool
    let onHover: (Bool) -> Void
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: .space12) {
                AvatarView.person(account.displayName, size: Constants.accountAvatarSize)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: .zero) {
                    Text(account.displayName)
                        .type(.body2(isCurrent ? .semibold : .regular))
                        .foregroundStyle(Color.regularChromeText)
                        .lineLimit(1)
                    Text(account.serverHost)
                        .type(.caption(.regular))
                        .foregroundStyle(Color.regularChromeSecondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: .zero)
                if account.isLocked {
                    IconKit.lock
                        .resizable()
                        .scaledToFit()
                        .bold()
                        .frame(width: Constants.chipIconSize, height: Constants.chipIconSize)
                        .foregroundStyle(Color.accent)
                        .frame(width: Constants.lockBadgeSize, height: Constants.lockBadgeSize)
                        .background(Circle().fill(Color.accent.opacity(Constants.lockBadgeFillOpacity)))
                        .accessibilityLabel(L10n.Lock.status)
                }
            }
            .padding(.horizontal, .space12)
            .lockMinHeight(Constants.accountRowHeight)
            .background {
                if isCurrent {
                    RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
                        .fill(Color.regularSelection)
                        .elevation(.level1)
                } else if isHovered {
                    RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
                        .fill(Color.regularChromeHover)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover(perform: onHover)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}

private struct MacLockAddAccountLabel: View {
    let isHovered: Bool
    let onHover: (Bool) -> Void

    var body: some View {
        HStack(spacing: .space12) {
            IconKit.plus
                .iconFrame(.iconXSmall)
                .foregroundStyle(Color.regularChromeSecondary)
                .frame(width: Constants.accountAvatarSize, height: Constants.accountAvatarSize)
                .background(Circle().strokeBorder(Color.regularChromeSecondary, style: .addAccountRing))
                .accessibilityHidden(true)
            Text(L10n.Settings.addAccount)
                .type(.body2(.regular))
                .foregroundStyle(Color.regularChromeText)
            Spacer(minLength: .zero)
            IconKit.chevronRight
                .iconFrame(.iconXSmall)
                .foregroundStyle(Color.regularChromeSecondary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, .space12)
        .lockMinHeight(Constants.accountRowHeight)
        .background {
            if isHovered {
                RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
                    .fill(Color.regularChromeHover)
            }
        }
        .contentShape(Rectangle())
        .onHover(perform: onHover)
    }
}

private extension View {
    func lockMinHeight(_ points: CGFloat) -> some View {
        #if os(macOS)
            regularMinHeight(points: points)
        #else
            frame(minHeight: points)
        #endif
    }
}

#Preview("SSO account") {
    LockView(store: Store(initialState: .preview(authMode: .oidc)) { LockFeature() })
        .previewCanvas(.settingsWindow)
}

#Preview("Password account") {
    LockView(store: Store(initialState: .preview(authMode: .local)) { LockFeature() })
        .previewCanvas(.settingsWindow)
}

#Preview("Other account") {
    var state = LockFeature.State.preview(authMode: .oidc)
    state.problem = .otherAccount
    return LockView(store: Store(initialState: state) { LockFeature() })
        .previewCanvas(.settingsWindow)
}

#Preview("Several accounts") {
    LockView(store: Store(initialState: .previewSeveralAccounts()) { LockFeature() })
        .previewCanvas(.settingsWindow)
}

#Preview("Signing in, dark") {
    var state = LockFeature.State.preview(authMode: .oidc)
    state.ssoPhase = .signingIn
    return LockView(store: Store(initialState: state) { LockFeature() })
        .previewCanvas(.settingsWindow)
        .environment(\.colorScheme, .dark)
}
