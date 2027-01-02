import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Constants {
    static let lockMarkSize: CGFloat = .size12
    static let chipIconSize: CGFloat = .size12
    static let accountAvatarSize: CGFloat = .size32
    static let accountRowHeight: CGFloat = .size48
    static let lockBadgeSize: CGFloat = .size24
    static let lockBadgeFillOpacity: Double = 0.18
}

#if os(iOS)
    enum LockSidebarWidthKey: PreferenceKey {
        static let defaultValue = CGFloat.zero

        static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
            value = max(value, nextValue())
        }
    }
#endif

struct MacLockView<UnlockButton: View>: View {
    let store: StoreOf<LockFeature>
    @ViewBuilder let unlockButton: () -> UnlockButton

    #if os(iOS)
        @State private var width = LoginWidth.roomForSidebar
    #endif

    var body: some View {
        MacLoginShell(cardKeyboard: .staysPut) {
            sidebar
            #if os(iOS)
                .background(GeometryReader { proxy in
                    Color.clear.preference(key: LockSidebarWidthKey.self, value: proxy.size.width)
                })
            #endif
        } content: {
            signIn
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

    private var signIn: some View {
        GeometryReader { proxy in
            ScrollView {
                signInColumn
                    .frame(minHeight: proxy.size.height)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
        }
        .macLoginColumn()
    }

    private var signInColumn: some View {
        VStack(spacing: .space16) {
            Spacer(minLength: .zero)
            if store.shouldUnlockWithSSO {
                VStack(spacing: .space32) {
                    LockSignInHeader(locked: LockedSignIn(account: store.account, onChangeServer: nil))
                    unlockButton()
                }
                .padding(.horizontal, .space24)
            } else if let signIn = store.scope(state: \.signIn, action: \.signIn.presented) {
                LoginFormView(
                    store: signIn,
                    shouldAutoFocus: true,
                    locked: locked
                )
            } else {
                LockSignInHeader(locked: locked)
                    .padding(.top, .space32)
            }
            if let problem = store.problem {
                DSNote(problem.message(account: store.account), kind: .error)
                    .padding(.horizontal, .space24)
                    .accessibilityIdentifier(AccessibilityIdentifiers.Lock.problem)
            }
            Spacer(minLength: .zero)
            Button(L10n.Settings.signOutButton) {
                store.send(.signOutButtonTapped)
            }
            .buttonStyle(.ds(.ghost, width: .full))
            .accessibilityIdentifier(AccessibilityIdentifiers.Lock.signOutButton)
            .disabled(store.isBusy)
            .padding(.bottom, .space24)
        }
    }

    private var locked: LockedSignIn {
        LockedSignIn(account: store.account) { store.send(.changeServerButtonTapped) }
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

    private func accountRows(_ accounts: [AccountSummary]) -> some View {
        VStack(alignment: .leading, spacing: .space4) {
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
        }
    }

    @ViewBuilder
    private var accountList: some View {
        let accounts = store.listedAccounts
        VStack(alignment: .leading, spacing: .space4) {
            Text(L10n.Settings.sectionAccounts)
                .type(.caption(.semibold))
                .foregroundStyle(Color.secondaryDS)
                .padding(.horizontal, .space12)
                .padding(.bottom, .space4)
                .accessibilityAddTraits(.isHeader)
            ViewThatFits(in: .vertical) {
                accountRows(accounts)
                ScrollView { accountRows(accounts) }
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
                        .foregroundStyle(Color.secondaryDS)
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
                .iconFrame(.size12)
                .foregroundStyle(Color.secondaryDS)
                .frame(width: Constants.accountAvatarSize, height: Constants.accountAvatarSize)
                .background(Circle().strokeBorder(Color.secondaryDS, style: .addAccountRing))
                .accessibilityHidden(true)
            Text(L10n.Settings.addAccount)
                .type(.body2(.regular))
                .foregroundStyle(Color.regularChromeText)
            Spacer(minLength: .zero)
            DSChevron()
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
