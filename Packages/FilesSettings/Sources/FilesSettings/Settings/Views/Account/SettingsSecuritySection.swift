import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct SettingsSecuritySection: View {
    let store: StoreOf<SettingsFeature>

    var body: some View {
        Section {
            if store.security.shouldShowPasswordRow {
                DSNavigationRow(
                    title: store.security.passwordStatus == .absent
                        ? L10n.Settings.rowAddPassword
                        : L10n.Settings.rowChangePassword,
                    icon: IconKit.lock
                ) {
                    store.send(.security(.changePasswordButtonTapped))
                }
                .disabled(store.account.isSigningOut)
            }
            if store.security.shouldShowTwoFactorRow {
                DSNavigationRow(title: L10n.TwoFactor.navigationTitle, icon: IconKit.twoFactor) {
                    store.send(.security(.twoFactorButtonTapped))
                }
                .accessibilityIdentifier(AccessibilityIdentifiers.Settings.twoFactorRow)
                .disabled(store.account.isSigningOut)
            }
            NavigationLink {
                RequireSignInView(store: store)
            } label: {
                SettingsValueLabel(
                    title: L10n.Settings.rowRequireSignIn,
                    value: store.requireSignIn?.lockAfter.title ?? L10n.Common.off,
                    icon: IconKit.key
                )
                .fullRowHitArea()
            }
            .accessibilityIdentifier(AccessibilityIdentifiers.Settings.requireSignInRow)
            .disabled(store.account.isSigningOut)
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

#Preview("Password account") {
    NavigationStack {
        DSGroupedList {
            SettingsSecuritySection(store: Store(initialState: .preview) { SettingsFeature() })
        }
    }
}
