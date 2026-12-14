import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SampleData
import SwiftUI

private enum Metrics {
    static let contentSpacing: CGFloat = .space16
    /// Between the "verify it's you" field and the "pick a new one" pair, and around the
    /// intro card, so the form reads as distinct groups rather than one long stack.
    static let groupSpacing: CGFloat = .space32
    static let horizontalPadding: CGFloat = .space16
    static let cardCornerRadius: CGFloat = .radiusCard
    static let cardPadding: CGFloat = .space12
    static let rowIconSize: CGFloat = .iconSmall
}

/// Self service password change, pushed from the Settings sign out row. Mirrors the web
/// client's `SettingsPassword.vue`.
public struct ChangePasswordView: View {
    @Bindable var store: StoreOf<ChangePasswordFeature>

    public init(store: StoreOf<ChangePasswordFeature>) {
        self.store = store
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.groupSpacing) {
                Card {
                    HStack(alignment: .top, spacing: .space8) {
                        IconKit.key
                            .resizable().scaledToFit()
                            .foregroundStyle(Color.secondaryDS)
                            .frame(width: Metrics.rowIconSize, height: Metrics.rowIconSize)
                            .padding(.top, .space2)
                        Text(store.mode.intro)
                            .type(.body3(.regular), style: .secondary)
                    }
                }

                if let error = store.errorMessage {
                    DSNote(error, kind: .error)
                }
                if store.hasSucceeded {
                    successBanner(L10n.ChangePassword.success)
                }

                if store.mode == .change {
                    LabeledField(L10n.ChangePassword.fieldCurrentPassword, uppercased: false) {
                        DSSecureField(
                            L10n.ChangePassword.fieldCurrentPassword,
                            text: $store.currentPassword.sending(\.currentPasswordChanged)
                        )
                        .textContentType(.password)
                    }
                }

                VStack(alignment: .leading, spacing: Metrics.contentSpacing) {
                    LabeledField(
                        L10n.ChangePassword.fieldNewPasswordLabel,
                        error: newPasswordErrorText,
                        uppercased: false
                    ) {
                        DSSecureField(
                            L10n.ChangePassword.fieldNewPasswordPrompt(CredentialRules.minimumPasswordLength),
                            text: $store.newPassword.sending(\.newPasswordChanged)
                        )
                        .textContentType(.newPassword)
                    }
                    LabeledField(
                        L10n.ChangePassword.fieldConfirmPasswordLabel,
                        error: confirmErrorText,
                        uppercased: false
                    ) {
                        DSSecureField(
                            L10n.ChangePassword.fieldConfirmPassword,
                            text: $store.confirmPassword.sending(\.confirmPasswordChanged)
                        )
                        .textContentType(.newPassword)
                        .onSubmit { store.send(.submitButtonTapped) }
                    }
                }

                DSButton(
                    store.mode.submitTitle,
                    style: .primary,
                    isLoading: store.isSubmitting
                ) {
                    store.send(.submitButtonTapped)
                }
                .disabled(!store.isSubmitEnabled)
                .padding(.top, .space4)
                .formActionAlignment()
            }
            .padding(.horizontal, Metrics.horizontalPadding)
            .padding(.vertical, Metrics.contentSpacing)
        }
        .backgroundGradient()
        .navigationTitle(store.mode.title)
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
    }

    private var newPasswordErrorText: String? {
        store.newPasswordError?.message
    }

    private var confirmErrorText: String? {
        store.confirmError?.message
    }

    private func successBanner(_ text: String) -> some View {
        Text(text)
            .type(.body3(.regular), style: .success)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Metrics.cardPadding)
            .background(
                RoundedRectangle(cornerRadius: Metrics.cardCornerRadius)
                    .fill(Color.positive.opacity(.opacityFaint))
            )
    }
}

#Preview("Empty") {
    NavigationStack {
        ChangePasswordView(
            store: Store(initialState: ChangePasswordFeature.State(
                serverURL: SampleServer.url
            )) {
                ChangePasswordFeature()
            }
        )
    }
}

#Preview("Error") {
    NavigationStack {
        ChangePasswordView(
            store: Store(initialState: {
                var state = ChangePasswordFeature.State(serverURL: URL(string: "https://x.example.com")!)
                state.currentPassword = "wrong"
                state.newPassword = "abcdef"
                state.confirmPassword = "abcdef"
                state.phase = .failed("Current password is incorrect.")
                return state
            }()) {
                ChangePasswordFeature()
            }
        )
    }
}

#Preview("Add password") {
    NavigationStack {
        ChangePasswordView(
            store: Store(initialState: ChangePasswordFeature.State(
                serverURL: SampleServer.url,
                mode: .add
            )) {
                ChangePasswordFeature()
            }
        )
    }
}

#Preview("Add password, error") {
    NavigationStack {
        ChangePasswordView(
            store: Store(initialState: {
                var state = ChangePasswordFeature.State(serverURL: URL(string: "https://x.example.com")!, mode: .add)
                state.newPassword = "abcdef"
                state.confirmPassword = "abcdef"
                state.phase = .failed("You already have password authentication.")
                return state
            }()) {
                ChangePasswordFeature()
            }
        )
    }
}

#Preview("Success") {
    NavigationStack {
        ChangePasswordView(
            store: Store(initialState: {
                var state = ChangePasswordFeature.State(serverURL: URL(string: "https://x.example.com")!)
                state.phase = .succeeded
                return state
            }()) {
                ChangePasswordFeature()
            }
        )
    }
}
