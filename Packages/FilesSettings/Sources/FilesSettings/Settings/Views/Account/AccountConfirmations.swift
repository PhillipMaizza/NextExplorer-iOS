import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesServerSettings
import Localization
import NXTSwiftUI
import SampleData
import SwiftUI

/// The account sign out confirmations (and, on the Mac, Change Password as a sheet). Settings
/// hosts them on iOS; the Mac hosts them at the window level so its sidebar account popover can
/// raise them from any section. No op setters:
/// each sheet is dismiss disabled and only closes through `DSAlertSheet`'s own buttons, which
/// drive the reducer directly. Sign out tears down the whole authenticated scope on confirm, so
/// a SwiftUI initiated dismiss would land in a dead store.
public struct AccountConfirmations: ViewModifier {
    let store: StoreOf<SettingsFeature>
    var isEnabled = true

    public init(store: StoreOf<SettingsFeature>, isEnabled: Bool = true) {
        self.store = store
        self.isEnabled = isEnabled
    }

    @Environment(\.isRegularLayout) private var isRegularLayout

    #if os(macOS)
        /// The main window and the Settings window both host these; the one that was active when
        /// the prompt was raised shows it, so it never appears twice or behind the wrong window.
        @State private var isPromptOwner = false
    #endif

    private var isPromptPending: Bool {
        store.account.isConfirmingSignOut || store.account.accountPendingRemoval != nil || store.account
            .accountPendingSwitch != nil || store.account.accountPendingSwitchConfirmation != nil
            || store.security.changePassword != nil || store.security.twoFactor != nil
    }

    private var shouldShowPrompts: Bool {
        #if os(macOS)
            isEnabled && isPromptOwner
        #else
            isEnabled
        #endif
    }

    static var isHostedByWindow: Bool {
        #if os(macOS)
            true
        #else
            false
        #endif
    }

    private var shouldHostSheets: Bool {
        Self.isHostedByWindow || isRegularLayout
    }

    /// The Mac window and the iPad Settings present Change Password as a sheet; the iPhone pushes it inside Settings.
    private var changePasswordStore: StoreOf<ChangePasswordFeature>? {
        guard shouldShowPrompts, shouldHostSheets else { return nil }
        return store.scope(state: \.security.changePassword, action: \.security.changePassword.presented)
    }

    private var twoFactorStore: StoreOf<TwoFactorFeature>? {
        guard shouldShowPrompts, shouldHostSheets else { return nil }
        return store.scope(state: \.security.twoFactor, action: \.security.twoFactor.presented)
    }

    private var signOutSheet: DSAlertSheet {
        DSAlertSheet(
            icon: .signOut,
            title: L10n.Settings.signOutAlertTitle,
            message: L10n.Settings.signOutMessage,
            confirmTitle: L10n.Settings.signOutButton,
            dismissTitle: L10n.Dialog.staySignedIn,
            role: .destructive,
            confirmState: store.account.isSigningOut ? .loading : .ready,
            onConfirm: { store.send(.account(.confirmSignOutButtonTapped)) },
            onDismiss: { store.send(.account(.cancelSignOutButtonTapped)) }
        )
    }

    private var removeAccountSheet: DSAlertSheet {
        DSAlertSheet(
            icon: .signOut,
            title: L10n.Settings.accountSignOutTitle,
            message: L10n.Settings.accountSignOutMessage(store.account.accountPendingRemoval?.displayName ?? ""),
            confirmTitle: L10n.Settings.signOutButton,
            dismissTitle: L10n.Dialog.staySignedIn,
            role: .destructive,
            onConfirm: { store.send(.account(.removeAccountConfirmed)) },
            onDismiss: { store.send(.account(.removeAccountCancelled)) }
        )
    }

    private var switchAccountSheet: DSAlertSheet {
        let account = store.account.accountPendingSwitchConfirmation
        return DSAlertSheet(
            icon: .switchAccount,
            title: L10n.Settings.switchAccountTitle,
            message: L10n.Settings.switchAccountMessage(account?.displayName ?? "", account?.serverHost ?? ""),
            confirmTitle: L10n.Settings.switchAccountButton,
            dismissTitle: L10n.Common.cancel,
            role: .standard,
            onConfirm: { store.send(.account(.switchAccountConfirmed)) },
            onDismiss: { store.send(.account(.switchAccountCancelled)) }
        )
    }

    private var discardSwitchSheet: DSAlertSheet {
        DSAlertSheet(
            icon: .warning,
            title: L10n.EditShare.discardTitle,
            message: L10n.TextPreview.unsavedMessage,
            confirmTitle: L10n.EditShare.discard,
            dismissTitle: L10n.EditShare.keepEditing,
            role: .destructive,
            onConfirm: { store.send(.account(.switchDiscardingChangesConfirmed)) },
            onDismiss: { store.send(.account(.switchDiscardingChangesCancelled)) }
        )
    }

    public func body(content: Content) -> some View {
        content
            .sheet(item: .presented(twoFactorStore) {
                if store.security.twoFactor != nil {
                    store.send(.security(.twoFactor(.dismiss)))
                }
            }) { twoFactorStore in
                RegularTwoFactorSheet(store: twoFactorStore) { store.send(.security(.twoFactor(.dismiss))) }
            }
            .sheet(item: .presented(changePasswordStore) {
                if store.security.changePassword != nil {
                    store.send(.security(.changePassword(.dismiss)))
                }
            }) { passwordStore in
                RegularChangePasswordSheet(store: passwordStore) { store.send(.security(.changePassword(.dismiss))) }
            }
            .dsAlert(isPresented: .shown(shouldShowPrompts && store.account.isConfirmingSignOut)) {
                signOutSheet
            }
            .dsAlert(isPresented: .shown(shouldShowPrompts && store.account.accountPendingRemoval != nil)) {
                removeAccountSheet
            }
            .dsAlert(isPresented: .shown(shouldShowPrompts && store.account.accountPendingSwitchConfirmation != nil)) {
                switchAccountSheet
            }
            .dsAlert(isPresented: .shown(shouldShowPrompts && store.account.accountPendingSwitch != nil)) {
                discardSwitchSheet
            }
        #if os(macOS)
            .onWindowPromptChange(for: AccountConfirmations.self, of: isPromptPending) { _, isOwner in
                isPromptOwner = isOwner
            }
        #endif
    }
}

@MainActor
private func confirmationsPreview(_ mutate: (inout SettingsFeature.State) -> Void) -> some View {
    var state = SettingsFeature.State(
        serverURL: SampleServer.cloudURL,
        user: User.preview
    )
    mutate(&state)
    return Color.clear
        .previewCanvas(.sheet)
        .modifier(AccountConfirmations(store: Store(initialState: state) { SettingsFeature() } withDependencies: {
            $0.filesClient = .previewValue
        }))
}

#Preview("Sign out") {
    confirmationsPreview { $0.account.accountChange = .confirmingSignOut }
}

#Preview("Sign out failed") {
    confirmationsPreview { $0.account.accountChange = .signOutFailed }
}

#Preview("Change password") {
    confirmationsPreview { $0.security.changePassword = ChangePasswordFeature.State(serverURL: $0.serverURL) }
}
