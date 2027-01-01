import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

public struct LockView: View {
    @Bindable var store: StoreOf<LockFeature>
    #if os(iOS)
        @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    public init(store: StoreOf<LockFeature>) {
        self.store = store
    }

    public var body: some View {
        Group {
            #if os(macOS)
                MacLockView(store: store) { actions }
            #elseif os(iOS)
                if horizontalSizeClass == .regular {
                    MacLockView(store: store) { actions }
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
        .dsAlert(isPresented: Binding(get: { isSignOutAlertShown }, set: { _ in })) {
            DSAlertSheet(
                icon: .signOut,
                title: L10n.Settings.signOutAlertTitle,
                message: L10n.Settings.signOutMessage,
                confirmTitle: L10n.Settings.signOutButton,
                dismissTitle: L10n.Dialog.staySignedIn,
                role: .destructive,
                isConfirmLoading: store.signOut.isRunning,
                onConfirm: { store.send(.signOutConfirmed) },
                onDismiss: { store.send(.signOutCancelled) }
            )
        }
        #if os(iOS)
        .resolvingScreen()
        #endif
    }

    private var actions: some View {
        VStack(spacing: .space8) {
            unlockButton
            signOutButton
        }
    }

    private var unlockButton: some View {
        Group {
            if store.shouldUnlockWithSSO {
                DSButton(
                    L10n.Login.ssoButton,
                    icon: IconKit.person,
                    style: .primary,
                    size: Self.unlockButtonSize,
                    isLoading: store.ssoPhase == .signingIn
                ) {
                    store.send(.ssoButtonTapped)
                }
            } else {
                DSButton(L10n.Lock.signIn, style: .primary, size: Self.unlockButtonSize) {
                    store.send(.signInButtonTapped)
                }
            }
        }
        .accessibilityIdentifier(AccessibilityIdentifiers.Lock.unlockButton)
        .disabled(store.isBusy)
    }

    private var signOutButton: some View {
        DSButton(L10n.Settings.signOutButton, style: .ghost, isLoading: showsSignOutSpinner) {
            store.send(.signOutButtonTapped)
        }
        .accessibilityIdentifier(AccessibilityIdentifiers.Lock.signOutButton)
        .disabled(store.isBusy)
    }

    private var isSignOutAlertShown: Bool {
        !showsSignOutSpinner && store.signOut != .idle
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
            .large
        #endif
    }

    #if os(iOS)
        private func signInSheet(_ loginStore: StoreOf<LoginFormFeature>) -> some View {
            LoginFormView(
                store: loginStore,
                shouldAutoFocus: true,
                presentation: .lock
            )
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
