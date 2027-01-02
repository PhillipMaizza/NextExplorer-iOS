import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import NXTSwiftUI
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
}

/// Self service password change, pushed from the Settings sign out row. Mirrors the web
/// client's `SettingsPassword.vue`.
public struct ChangePasswordView: View {
    @Bindable var store: StoreOf<ChangePasswordFeature>
    @FocusState private var field: Field?

    private enum Field {
        case current
        case new
        case confirmation

        static func first(in mode: ChangePasswordFeature.Mode) -> Self {
            switch mode {
            case .change: .current
            case .add: .new
            }
        }
    }

    public init(store: StoreOf<ChangePasswordFeature>) {
        self.store = store
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.groupSpacing) {
                if store.mode == .change {
                    LabeledField(L10n.ChangePassword.fieldCurrentPassword) {
                        DSSecureField(
                            L10n.ChangePassword.fieldCurrentPassword,
                            text: $store.currentPassword.sending(\.currentPasswordChanged),
                            prompt: Text(""),
                            error: store.currentPasswordError
                        )
                        .textContentType(.password)
                        .fieldStep(.current, in: $field, next: .new)
                    }
                }

                VStack(alignment: .leading, spacing: Metrics.contentSpacing) {
                    LabeledField(L10n.ChangePassword.fieldNewPasswordLabel) {
                        DSSecureField(
                            L10n.ChangePassword.fieldNewPasswordLabel,
                            text: $store.newPassword.sending(\.newPasswordChanged),
                            prompt: Text(
                                L10n.ChangePassword
                                    .fieldNewPasswordPrompt(CredentialRules.minimumPasswordLength)
                            ),
                            error: newPasswordErrorText
                        )
                        .textContentType(.newPassword)
                        .fieldStep(.new, in: $field, next: .confirmation)
                    }
                    LabeledField(L10n.ChangePassword.fieldConfirmPasswordLabel) {
                        DSSecureField(
                            L10n.ChangePassword.fieldConfirmPassword,
                            text: $store.confirmPassword.sending(\.confirmPasswordChanged),
                            error: confirmErrorText
                        )
                        .textContentType(.newPassword)
                        .lastFieldStep(.confirmation, in: $field) { store.send(.submitButtonTapped) }
                    }
                }

                if let error = store.errorMessage {
                    DSNote(error, kind: .error)
                }

                Button(store.mode.submitTitle) {
                    store.send(.submitButtonTapped)
                }
                .buttonStyle(.ds(.primary, width: .full, isLoading: store.isSubmitting))
                .disabled(!store.isSubmitEnabled)
                .padding(.top, .space4)
                .formActionAlignment()
            }
            .padding(.horizontal, Metrics.horizontalPadding)
            .padding(.vertical, Metrics.contentSpacing)
        }
        .backgroundGradient(bottomEdge: .faded)
        .navigationTitle(store.mode.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                InfoSheetButton(title: store.mode.title, message: store.mode.intro)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .onAppear { field = .first(in: store.mode) }
    }

    private var newPasswordErrorText: String? {
        store.newPasswordError?.message
    }

    private var confirmErrorText: String? {
        store.confirmError?.message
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
