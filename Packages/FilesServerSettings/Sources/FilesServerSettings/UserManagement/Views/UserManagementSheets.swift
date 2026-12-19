import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    static let sheetContentSpacing: CGFloat = .space24
    static let sheetHorizontalPadding: CGFloat = .space24
}

// MARK: Create User sheet

struct CreateUserSheet: View {
    @Bindable var store: StoreOf<UserManagementFeature>
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        DSDynamicHeightSheet(maxHeightFraction: DSSheetHeight.tallFraction) {
            VStack(alignment: .leading, spacing: Metrics.sheetContentSpacing) {
                DSSheetHeader(
                    icon: IconKit.people,
                    title: L10n.UserManagement.createNavigationTitle,
                    closeAccessibilityLabel: L10n.Common.close,
                    onClose: { dismiss() }
                )

                if let sheet = store.createSheet {
                    if let error = sheet.errorMessage {
                        DSNote(error, kind: .error)
                    }
                    LabeledField(L10n.UserManagement.createEmailField, error: sheet.emailError, uppercased: false) {
                        DSTextField(
                            L10n.UserManagement.createEmailPlaceholder,
                            text: $store.createEmail
                        )
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    }
                    LabeledField(
                        L10n.UserManagement.createUsernameField,
                        error: sheet.usernameError,
                        uppercased: false
                    ) {
                        DSTextField(
                            L10n.UserManagement.createUsernamePlaceholder,
                            text: $store.createUsername
                        )
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    }
                    LabeledField(L10n.Common.password, error: sheet.passwordError, uppercased: false) {
                        DSSecureField(
                            L10n.UserManagement.createPasswordPlaceholder(CredentialRules.minimumPasswordLength),
                            text: $store.createPassword
                        )
                        .onSubmit { store.send(.createSubmitButtonTapped) }
                    }
                    DSToggleRow(
                        title: L10n.UserManagement.createGrantAdminToggle,
                        subtitle: L10n.UserManagement.createGrantAdminSubtitle,
                        icon: IconKit.shield,
                        isOn: $store.isNewUserAdmin
                    )
                    .dsCard()
                }
            }
            .padding(.horizontal, Metrics.sheetHorizontalPadding)
            .padding(.vertical, Metrics.sheetContentSpacing)
        } footer: {
            DSSheetFooter {
                DSButton(
                    L10n.UserManagement.createSubmit,
                    style: .primary,
                    isLoading: store.createSheet?.isSubmitting ?? false
                ) {
                    store.send(.createSubmitButtonTapped)
                }
                .disabled(!(store.createSheet?.isSubmitEnabled ?? false))
            }
        }
    }
}

// MARK: Set password sheet

struct SetPasswordSheet: View {
    @Bindable var store: StoreOf<UserManagementFeature>
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        DSDynamicHeightSheet(maxHeightFraction: DSSheetHeight.tallFraction) {
            VStack(alignment: .leading, spacing: Metrics.sheetContentSpacing) {
                DSSheetHeader(
                    icon: IconKit.key,
                    title: L10n.UserManagement.setPasswordNavigationTitle,
                    closeAccessibilityLabel: L10n.Common.close,
                    onClose: { dismiss() }
                )

                if let sheet = store.passwordSheet {
                    if let error = sheet.errorMessage {
                        DSNote(error, kind: .error)
                    }
                    Text(
                        sheet.hasExistingPassword
                            ? L10n.UserManagement.setPasswordResetIntro(sheet.userLabel)
                            : L10n.UserManagement.setPasswordSetIntro(sheet.userLabel)
                    )
                    .type(.body3(.regular), style: .secondary)

                    LabeledField(
                        L10n.UserManagement.setPasswordNewField,
                        error: sheet.passwordError,
                        uppercased: false
                    ) {
                        DSSecureField(
                            L10n.UserManagement.setPasswordPlaceholder(CredentialRules.minimumPasswordLength),
                            text: $store.newPassword
                        )
                        .onSubmit { store.send(.passwordSubmitButtonTapped) }
                    }
                }
            }
            .padding(.horizontal, Metrics.sheetHorizontalPadding)
            .padding(.vertical, Metrics.sheetContentSpacing)
        } footer: {
            DSSheetFooter {
                DSButton(
                    (store.passwordSheet?.hasExistingPassword ?? false)
                        ? L10n.UserManagement.setPasswordResetTitle
                        : L10n.UserManagement.setPasswordSetTitle,
                    style: .primary,
                    isLoading: store.passwordSheet?.isSubmitting ?? false
                ) {
                    store.send(.passwordSubmitButtonTapped)
                }
                .disabled(!(store.passwordSheet?.isSubmitEnabled ?? false))
            }
        }
    }
}

@MainActor
private func sheetPreview(
    _ sheet: (StoreOf<UserManagementFeature>) -> some View,
    mutate: (inout UserManagementFeature.State) -> Void
) -> some View {
    let content = sheet(Store(initialState: previewListState(mutate)) { UserManagementFeature() })
    return Color.clear.dsSheet(isPresented: .constant(true)) { content }
}

#Preview("Create user") {
    sheetPreview(CreateUserSheet.init) { $0.createSheet = UserManagementFeature.CreateUserState() }
}

#Preview("Create user: username taken") {
    sheetPreview(CreateUserSheet.init) {
        $0.createSheet = UserManagementFeature.CreateUserState(username: "jamie", takenUsernames: ["jamie"])
    }
}

#Preview("Create user: error") {
    sheetPreview(CreateUserSheet.init) {
        var sheet = UserManagementFeature.CreateUserState()
        sheet.email = "jane@"
        sheet.username = "jane"
        sheet.phase = .failed(L10n.UserManagement.errorEmailInvalid)
        $0.createSheet = sheet
    }
}

#Preview("Set password") {
    sheetPreview(SetPasswordSheet.init) {
        $0.passwordSheet = UserManagementFeature.PasswordSheetState(
            userID: "u2",
            userLabel: SampleName.janeDoe,
            hasExistingPassword: false
        )
    }
}

#Preview("Replace password") {
    sheetPreview(SetPasswordSheet.init) {
        $0.passwordSheet = UserManagementFeature.PasswordSheetState(
            userID: "u2",
            userLabel: SampleName.janeDoe,
            hasExistingPassword: true,
            password: "short"
        )
    }
}
