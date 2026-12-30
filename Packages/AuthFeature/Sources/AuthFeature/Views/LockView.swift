import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

public struct LockView: View {
    @Bindable var store: StoreOf<LockFeature>
    #if os(iOS)
        @Environment(\.horizontalSizeClass) private var horizontalSizeClass
        @State private var sidebarWidth = CGFloat.zero
    #endif

    public init(store: StoreOf<LockFeature>) {
        self.store = store
    }

    public var body: some View {
        Group {
            #if os(macOS)
                MacLockView(store: store) { unlockButton }
            #elseif os(iOS)
                if horizontalSizeClass == .regular {
                    MacLockView(store: store) { unlockButton }
                        .onPreferenceChange(LockSidebarWidthKey.self) { sidebarWidth = $0 }
                } else {
                    LockPhoneView(store: store) {
                        unlockButton
                    } signOut: {
                        signOutButton
                    }
                    .sheet(
                        item: $store.scope(state: \.signIn, action: \.signIn),
                        onDismiss: { store.send(.signInSheetDismissed) },
                        content: signInSheet
                    )
                }
            #endif
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityIdentifiers.Lock.screen)
        .dsAlert(isShown: isSignOutAlertShown, placement: signOutPlacement) {
            DSAlertSheet(
                icon: .signOut,
                title: L10n.Settings.signOutNamedTitle(store.account.displayName),
                message: L10n.Settings.accountSignOutMessage,
                confirmTitle: L10n.Settings.signOutButton,
                dismissTitle: L10n.Dialog.staySignedIn,
                role: .destructive,
                confirmState: store.signOut.isRunning ? .loading : .ready,
                onConfirm: { store.send(.signOutConfirmed) },
                onDismiss: { store.send(.signOutCancelled) }
            )
        }
        #if os(iOS)
        .resolvingScreen()
        #endif
    }

    private var unlockButton: some View {
        Group {
            if store.shouldUnlockWithSSO {
                Button {
                    store.send(.ssoButtonTapped)
                } label: {
                    DSButtonLabel(L10n.Login.ssoButton, icon: IconKit.singleSignOn)
                }
                .buttonStyle(.ds(
                    .primary,
                    size: Self.unlockButtonSize,
                    width: .full,
                    isLoading: store.ssoPhase == .signingIn
                ))
            } else {
                Button(L10n.Lock.signIn) {
                    store.send(.signInButtonTapped)
                }
                .buttonStyle(.ds(.primary, size: Self.unlockButtonSize, width: .full))
            }
        }
        .accessibilityIdentifier(AccessibilityIdentifiers.Lock.unlockButton)
        .disabled(store.isBusy)
    }

    private var signOutButton: some View {
        Button(L10n.Settings.signOutButton) {
            store.send(.signOutButtonTapped)
        }
        .buttonStyle(.ds(.ghost, width: .full, isLoading: showsSignOutSpinner))
        .accessibilityIdentifier(AccessibilityIdentifiers.Lock.signOutButton)
        .disabled(store.isBusy)
    }

    private var isSignOutAlertShown: Bool {
        !showsSignOutSpinner && store.signOut != .idle
    }

    private var signOutPlacement: DialogPlacement {
        #if os(macOS)
            .sheet
        #else
            horizontalSizeClass == .regular ? .inline(leadingInset: sidebarWidth) : .sheet
        #endif
    }

    private var showsSignOutSpinner: Bool {
        #if os(macOS)
            false
        #else
            horizontalSizeClass != .regular && store.signOut.isRunning
        #endif
    }

    private static var unlockButtonSize: DSButtonSize {
        #if os(macOS)
            .medium
        #elseif os(iOS)
            .medium
        #endif
    }

    #if os(iOS)
        private func signInSheet(_ loginStore: StoreOf<LoginFormFeature>) -> some View {
            ScrollView {
                LoginFormView(
                    store: loginStore,
                    presentation: .lock,
                    locked: LockedSignIn(account: store.account, onChangeServer: nil)
                )
            }
            .scrollBounceBehavior(.basedOnSize)
            .overlay(alignment: .topTrailing) {
                DSCloseButton { store.send(.signIn(.dismiss)) }
                    .padding(.space24)
            }
            .environment(\.regularInsetFill, .regularSegment)
            .presentationBackground(Color.regularCard)
        }
    #endif
}

#Preview("SSO account") {
    LockView(store: Store(initialState: .preview(authMode: .oidc)) { LockFeature() })
}

#Preview("Password account") {
    LockView(store: Store(initialState: .preview(authMode: .local)) { LockFeature() })
}

#Preview("Signing in") {
    var state = LockFeature.State.preview(authMode: .oidc)
    state.ssoPhase = .signingIn
    return LockView(store: Store(initialState: state) { LockFeature() })
}

#Preview("Other account") {
    var state = LockFeature.State.preview(authMode: .oidc)
    state.problem = .otherAccount
    return LockView(store: Store(initialState: state) { LockFeature() })
}

#Preview("Sign in failed") {
    var state = LockFeature.State.preview(authMode: .local)
    state.problem = .signInFailed(.network("offline"))
    return LockView(store: Store(initialState: state) { LockFeature() })
}

#Preview("Confirm sign out") {
    var state = LockFeature.State.preview(authMode: .local)
    state.signOut = .confirming
    return LockView(store: Store(initialState: state) { LockFeature() })
}

#Preview("iPad, password account") {
    LockView(store: Store(initialState: .preview(authMode: .local)) { LockFeature() })
        .environment(\.horizontalSizeClass, .regular)
}

#Preview("iPad, other account") {
    var state = LockFeature.State.preview(authMode: .oidc)
    state.problem = .otherAccount
    return LockView(store: Store(initialState: state) { LockFeature() })
        .environment(\.horizontalSizeClass, .regular)
}
