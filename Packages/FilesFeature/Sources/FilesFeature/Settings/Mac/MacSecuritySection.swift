#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    struct MacSecuritySection: View {
        let store: StoreOf<SettingsFeature>

        private var requireSignIn: RequireSignIn? {
            store.requireSignIn
        }

        var body: some View {
            FormGroup(L10n.Settings.sectionSecurity) {
                if store.shouldShowPasswordRow {
                    FormRow(L10n.Common.password) {
                        actionButton(L10n.MacSettings.changePassword) { store.send(.changePasswordButtonTapped) }
                    }
                }
                if store.shouldShowTwoFactorRow {
                    FormRow(L10n.TwoFactor.navigationTitle) {
                        actionButton(L10n.TwoFactor.manageButton) { store.send(.twoFactorButtonTapped) }
                    }
                }
                FormRow {
                    let detail = store.clientCertificateStatus.settingsDetail()
                    if detail.isEmpty {
                        Text(L10n.Settings.clientCertificate)
                    } else {
                        FormRowTitle(title: L10n.Settings.clientCertificate, subtitle: detail)
                    }
                } control: {
                    actionButton(L10n.ellipsized(L10n.Login.manageClientCertificate)) {
                        store.send(.clientCertificateButtonTapped)
                    }
                }
                MacSwitchRow(
                    L10n.RequireSignIn.toggle,
                    help: L10n.RequireSignIn.footer,
                    isOn: store.isRequiringSignIn
                )
                .accessibilityIdentifier(AccessibilityIdentifiers.Settings.requireSignInToggle)
                if let requireSignIn {
                    FormRow(L10n.RequireSignIn.sectionLock) {
                        DSPopup(
                            L10n.RequireSignIn.sectionLock,
                            valueLabel: requireSignIn.lockAfter.title,
                            selection: store.requireSignIn(\.lockAfter)
                        ) {
                            ForEach(RequireSignIn.LockAfter.allCases, id: \.self) { option in
                                Text(option.title).tag(option)
                            }
                        }
                    }
                    MacSwitchRow(
                        L10n.RequireSignIn.keepOfflineFiles,
                        help: L10n.RequireSignIn.keepOfflineFilesFooter,
                        isOn: store.requireSignIn(\.shouldKeepOfflineFiles)
                    )
                }
            }
            .disabled(store.isSigningOut)
        }

        private func actionButton(_ title: String, action: @escaping () -> Void) -> some View {
            Button(title, action: action)
                .buttonStyle(.macDS(.secondary, size: .small))
                .fixedSize()
        }
    }

    #Preview("Off") {
        FormPage {
            MacSecuritySection(store: Store(initialState: .preview) { SettingsFeature() })
        }
        .previewCanvas(.settingsPane)
        .background(Color.macCard)
    }

    #Preview("On") {
        FormPage {
            MacSecuritySection(store: Store(initialState: .previewRequiringSignIn) { SettingsFeature() })
        }
        .previewCanvas(.settingsPane)
        .background(Color.macCard)
    }
#endif
