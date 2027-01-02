import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesServerSettings
import Localization
import SwiftUI

struct SettingsSecuritySection: View {
    let store: StoreOf<SettingsFeature>

    var body: some View {
        Section {
            if store.security.shouldShowPasswordRow || store.security.isPasswordRowLoading {
                DSNavigationRow(
                    title: store.security.passwordStatus.rowTitle,
                    icon: IconKit.lock,
                    isLoading: store.security.isPasswordRowLoading
                ) {
                    store.send(.security(.changePasswordButtonTapped))
                }
                .disabled(store.account.isBusy)
            }
            if store.security.shouldShowTwoFactorRow || store.security.isTwoFactorRowLoading {
                DSNavigationRow(
                    title: L10n.TwoFactor.navigationTitle,
                    icon: IconKit.twoFactor,
                    isLoading: store.security.isTwoFactorRowLoading
                ) {
                    store.send(.security(.twoFactorButtonTapped))
                }
                .accessibilityIdentifier(AccessibilityIdentifiers.Settings.twoFactorRow)
                .disabled(store.account.isBusy)
            }
            NavigationLink {
                RequireSignInView(store: store)
            } label: {
                SettingsValueLabel(
                    title: L10n.Settings.rowRequireSignIn,
                    value: store.requireSignIn?.lockAfter.title ?? L10n.Common.off,
                    icon: IconKit.shield
                )
                .fullRowHitArea()
            }
            .navigationLinkIndicatorVisibility(.hidden)
            .accessibilityIdentifier(AccessibilityIdentifiers.Settings.requireSignInRow)
            .disabled(store.account.isBusy)
            DSNavigationRow(title: L10n.ApiTokens.navigationTitle, icon: IconKit.key) {
                store.send(.security(.apiTokensButtonTapped))
            }
            .accessibilityIdentifier(AccessibilityIdentifiers.Settings.apiTokensRow)
        } header: {
            SettingsSectionHeader(L10n.Settings.sectionSecurity)
        }
        .listRowBackground(Color.backgroundSecondary)
    }
}

extension SettingsFeature.State {
    var requireSignIn: RequireSignIn? {
        activeAccount.requireSignIn
    }

    var isRequiringSignIn: Bool {
        requireSignIn != nil
    }

    var lockAfter: RequireSignIn.LockAfter {
        (requireSignIn ?? RequireSignIn()).lockAfter
    }

    var shouldKeepOfflineFiles: Bool {
        (requireSignIn ?? RequireSignIn()).shouldKeepOfflineFiles
    }
}

extension RequireSignIn.LockAfter {
    var title: String {
        switch self {
        case .appStart: L10n.RequireSignIn.appStart
        case .immediately: L10n.RequireSignIn.immediately
        case .thirtySeconds: L10n.RequireSignIn.thirtySeconds
        case .oneMinute: L10n.RequireSignIn.oneMinute
        case .fiveMinutes: L10n.RequireSignIn.fiveMinutes
        }
    }
}

private extension AccountSecurityFeature.PasswordStatus {
    var rowTitle: String {
        switch self {
        case .absent: L10n.Settings.rowAddPassword
        case .unknown, .present, .unconfirmed: L10n.Settings.rowChangePassword
        }
    }
}

#Preview("Password account") {
    NavigationStack {
        DSGroupedList {
            SettingsSecuritySection(store: Store(initialState: .preview) { SettingsFeature() })
        }
    }
}
