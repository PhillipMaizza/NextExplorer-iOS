import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import NXTSwiftUI
import SwiftUI

private enum Metrics {
    static let sheetContentSpacing: CGFloat = .space24
    static let sheetHorizontalPadding: CGFloat = .space24
}

// MARK: Create User sheet

struct CreateUserSheet: View {
    @Bindable var store: StoreOf<UserManagementFeature>
    @Environment(\.dismiss) private var dismiss
    @FocusState private var field: Field?

    private enum Field {
        case email
        case username
        case password
    }

    var body: some View {
        DSDynamicHeightSheet(maxHeightFraction: DSSheetHeight.tallFraction) {
            VStack(alignment: .leading, spacing: Metrics.sheetContentSpacing) {
                DSSheetHeader(
                    icon: IconKit.people,
                    title: L10n.UserManagement.createNavigationTitle,
                    closeAccessibilityLabel: L10n.Common.close,
                    onClose: { dismiss() }
                )
                .disabled(store.createSheet?.isSubmitting == true)

                if let sheet = store.createSheet {
                    LabeledField(L10n.UserManagement.createEmailField) {
                        DSTextField(
                            L10n.UserManagement.createEmailField,
                            text: $store.createEmail,
                            prompt: Text(L10n.Common.emailPlaceholder),
                            error: sheet.emailError
                        )
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .fieldStep(.email, in: $field, next: .username)
                    }
                    LabeledField(L10n.UserManagement.createUsernameField) {
                        DSTextField(
                            L10n.UserManagement.createUsernameField,
                            text: $store.createUsername,
                            prompt: Text(L10n.UserManagement.createUsernamePlaceholder),
                            error: sheet.usernameError
                        )
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .fieldStep(.username, in: $field, next: .password)
                    }
                    LabeledField(L10n.Common.password) {
                        DSSecureField(
                            L10n.Common.password,
                            text: $store.createPassword,
                            prompt: Text(
                                L10n.UserManagement
                                    .createPasswordPlaceholder(CredentialRules.minimumPasswordLength)
                            ),
                            error: sheet.passwordError
                        )
                        .textContentType(.newPassword)
                        .lastFieldStep(.password, in: $field) { store.send(.createSubmitButtonTapped) }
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
                VStack(spacing: .space12) {
                    if let error = store.createSheet?.errorMessage {
                        DSNote(error, kind: .error)
                    }
                    Button(L10n.UserManagement.createSubmit) {
                        store.send(.createSubmitButtonTapped)
                    }
                    .buttonStyle(.ds(.primary, width: .full, isLoading: store.createSheet?.isSubmitting ?? false))
                    .disabled(!(store.createSheet?.isSubmitEnabled ?? false))
                }
            }
        }
        .dsDiscardGuard(
            isDirty: store.createSheet?.isDirty == true,
            canSave: store.createSheet?.isSubmitEnabled == true
        ) {
            store.send(.createSubmitButtonTapped)
        }
        .onAppear { field = .email }
    }
}

// MARK: Set password sheet

struct SetPasswordSheet: View {
    @Bindable var store: StoreOf<UserManagementFeature>
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isFieldFocused: Bool

    private func intro(_ sheet: UserManagementFeature.PasswordSheetState) -> String {
        sheet.hasExistingPassword
            ? L10n.UserManagement.setPasswordResetIntro(sheet.userLabel)
            : L10n.UserManagement.setPasswordSetIntro(sheet.userLabel)
    }

    var body: some View {
        DSDynamicHeightSheet(maxHeightFraction: DSSheetHeight.tallFraction) {
            VStack(alignment: .leading, spacing: Metrics.sheetContentSpacing) {
                DSSheetHeader(
                    icon: IconKit.lock,
                    title: L10n.UserManagement.setPasswordNavigationTitle,
                    message: store.passwordSheet.map(intro),
                    closeAccessibilityLabel: L10n.Common.close,
                    onClose: { dismiss() }
                )
                .disabled(store.passwordSheet?.isSubmitting == true)

                if let sheet = store.passwordSheet {
                    LabeledField(L10n.UserManagement.setPasswordNewField) {
                        DSSecureField(
                            L10n.UserManagement.setPasswordNewField,
                            text: $store.newPassword,
                            prompt: Text(
                                L10n.UserManagement
                                    .setPasswordPlaceholder(CredentialRules.minimumPasswordLength)
                            ),
                            error: sheet.passwordError
                        )
                        .textContentType(.newPassword)
                        .focused($isFieldFocused)
                        .submitLabel(.go)
                        .onSubmit { store.send(.passwordSubmitButtonTapped) }
                    }
                }
            }
            .padding(.horizontal, Metrics.sheetHorizontalPadding)
            .padding(.vertical, Metrics.sheetContentSpacing)
        } footer: {
            DSSheetFooter {
                VStack(spacing: .space12) {
                    if let error = store.passwordSheet?.errorMessage {
                        DSNote(error, kind: .error)
                    }
                    Button(
                        (store.passwordSheet?.hasExistingPassword ?? false)
                            ? L10n.UserManagement.setPasswordResetTitle
                            : L10n.UserManagement.setPasswordSetTitle
                    ) {
                        store.send(.passwordSubmitButtonTapped)
                    }
                    .buttonStyle(.ds(.primary, width: .full, isLoading: store.passwordSheet?.isSubmitting ?? false))
                    .disabled(!(store.passwordSheet?.isSubmitEnabled ?? false))
                }
            }
        }
        .dsDiscardGuard(
            isDirty: store.passwordSheet?.password.isEmpty == false,
            canSave: store.passwordSheet?.isSubmitEnabled == true
        ) {
            store.send(.passwordSubmitButtonTapped)
        }
        .onAppear { isFieldFocused = true }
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
