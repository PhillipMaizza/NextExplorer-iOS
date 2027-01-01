import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesServerSettings
import FilesSupport
import Localization
import SwiftUI

struct RegularSecuritySection: View {
    @Bindable var store: StoreOf<SettingsFeature>

    private var requireSignIn: RequireSignIn? {
        store.requireSignIn
    }

    var body: some View {
        FormGroup(L10n.Settings.sectionSecurity) {
            if store.security.shouldShowPasswordRow {
                FormRow(L10n.Common.password) {
                    actionButton(
                        store.security.passwordStatus.buttonTitle
                    ) {
                        store.send(.security(.changePasswordButtonTapped))
                    }
                }
            }
            if store.security.shouldShowTwoFactorRow {
                FormRow(L10n.TwoFactor.navigationTitle) {
                    actionButton(L10n.TwoFactor.manageButton) { store.send(.security(.twoFactorButtonTapped)) }
                        .accessibilityIdentifier(AccessibilityIdentifiers.Settings.twoFactorRow)
                }
            }
            FormRow {
                let detail = store.security.clientCertificateDetail
                if detail.isEmpty {
                    Text(L10n.Settings.clientCertificate)
                } else {
                    FormRowTitle(title: L10n.Settings.clientCertificate, subtitle: detail)
                }
            } control: {
                actionButton(L10n.Login.manageClientCertificate) {
                    store.send(.security(.clientCertificateButtonTapped))
                }
            }
            RegularSwitchRow(
                L10n.RequireSignIn.toggle,
                help: L10n.RequireSignIn.footer,
                isOn: $store.isRequiringSignIn.sending(\.security.requireSignInToggled)
            )
            .accessibilityIdentifier(AccessibilityIdentifiers.Settings.requireSignInToggle)
            if let requireSignIn {
                FormRow(L10n.RequireSignIn.sectionLock) {
                    DSPopup(
                        L10n.RequireSignIn.sectionLock,
                        valueLabel: requireSignIn.lockAfter.title,
                        selection: $store.lockAfter.sending(\.security.lockAfterChanged)
                    ) {
                        ForEach(RequireSignIn.LockAfter.allCases, id: \.self) { option in
                            Text(option.title).tag(option)
                        }
                    }
                }
                RegularSwitchRow(
                    L10n.RequireSignIn.keepOfflineFiles,
                    help: L10n.RequireSignIn.keepOfflineFilesFooter,
                    isOn: $store.shouldKeepOfflineFiles.sending(\.security.shouldKeepOfflineFilesChanged)
                )
            }
        }
        .disabled(store.account.isSigningOut)
    }

    private func actionButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.ds(.secondary, size: .small))
            .fixedSize()
    }
}

private extension AccountSecurityFeature.PasswordStatus {
    var buttonTitle: String {
        switch self {
        case .absent: L10n.Settings.rowAddPassword
        case .unknown, .present, .unconfirmed: L10n.MacSettings.changePassword
        }
    }
}

#Preview("Off") {
    FormPage {
        RegularSecuritySection(store: Store(initialState: .preview) { SettingsFeature() })
    }
    .previewCanvas(.settingsPane)
    .background(Color.regularCard)
}

#Preview("On") {
    FormPage {
        RegularSecuritySection(store: Store(initialState: .previewRequiringSignIn) { SettingsFeature() })
    }
    .previewCanvas(.settingsPane)
    .background(Color.regularCard)
}
