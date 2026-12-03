import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Constants {
    static let checkmarkSize: CGFloat = .iconSmall
    #if os(macOS)
        static let identifierPrompt = L10n.Login.identifierField
        static let maskedPasswordPlaceholder = L10n.Login.passwordField
        static let spacing: CGFloat = .space24
        static let horizontalPadding: CGFloat = .space16
        static let topPadding: CGFloat = .space32
        static let bottomPadding: CGFloat = .zero
    #else
        static let spacing: CGFloat = .space24
        static let identifierPrompt = "name@company.com"
        static let maskedPasswordPlaceholder = "••••••••"
        static let horizontalPadding: CGFloat = .space24
        static let topPadding: CGFloat = .space32
        static let bottomPadding: CGFloat = .space24
    #endif
    /// Focusing the identifier the instant the page appears races its slide in: the field takes
    /// focus before its frame settles, and a keyboard AutoFill made then silently fails.
    /// Waiting out the page transition avoids that.
    static let identifierAutoFocusDelay: Duration = .seconds(0.4)
}

/// The sign in form's second page: the server's name with a way back, then email and password,
/// SSO, or both, as the server offers them.
struct LoginCredentialsPage: View {
    private enum Field: Hashable {
        case identifier
        case password
    }

    let store: StoreOf<LoginFormFeature>
    let horizontalSizeClass: UserInterfaceSizeClass?
    let identifierShakeTrigger: CGFloat
    let passwordShakeTrigger: CGFloat
    let isIdentifierFieldInvalid: Bool
    let isPasswordFieldInvalid: Bool
    let displayedErrorMessage: String?
    /// Where each sign in button sits in `LoginCoordinateSpace.root`, the seed of its flood.
    @Binding var submitButtonRect: CGRect
    @Binding var ssoButtonRect: CGRect
    var locked: LockedSignIn?

    @FocusState private var focusedField: Field?

    var body: some View {
        LoginPageScroll(isEmbedded: locked != nil, horizontalSizeClass: horizontalSizeClass) { form }
            .task {
                guard locked != nil, isLocalEnabled else { return }
                try? await DSMotion.waitForStep(Constants.identifierAutoFocusDelay)
                guard !Task.isCancelled else { return }
                focusedField = .password
            }
            .animation(DSMotion.appear, value: store.isSignInLogOffered)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: Constants.spacing) {
            heading
            if let summary = store.certificateInUse {
                LoginCertificateStatus(summary: summary) {
                    focusedField = nil
                    store.send(.changeClientCertificateTapped)
                }
            }
            if isLocalEnabled {
                if locked == nil {
                    labeled(L10n.Login.identifierField) { identifierField }
                }
                labeled(L10n.Login.passwordField) { passwordField }
                #if os(iOS)
                    errorNote
                #endif
                if store.scheme == .http {
                    DSNote(L10n.Login.plaintextWarning, kind: .warning)
                }
            }
            if isSSOOnly, store.authStatus?.isOIDCEnabled == true {
                DSNote(L10n.Login.ssoOnlyNote, kind: .info)
            }
            if isLocalEnabled {
                continueButton
            }
            if store.authStatus?.isOIDCEnabled == true {
                if !isSSOOnly {
                    LoginOrDivider()
                }
                LoginSSOButton(
                    phase: store.oidcPhase,
                    isSSOOnly: isSSOOnly,
                    buttonRect: $ssoButtonRect,
                    action: { submit(.ssoButtonTapped) }
                )
                if store.certificateInUse != nil {
                    Text(L10n.Login.ssoClientCertificateNote)
                        .type(.body3(.regular), style: .secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            #if os(macOS)
                errorNote
            #else
                if horizontalSizeClass == .compact {
                    Spacer(minLength: .zero)
                    if store.isSignInLogOffered {
                        LoginDiagnosticsButton(diagnostics: store.diagnostics, isRow: true)
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                }
            #endif
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Constants.horizontalPadding)
        .padding(.top, Constants.topPadding)
        .padding(.bottom, Constants.bottomPadding)
    }

    @ViewBuilder
    private var heading: some View {
        if let locked {
            LockSignInHeader(locked: locked)
        } else {
            standardHeading
        }
    }

    @ViewBuilder
    private var standardHeading: some View {
        #if os(iOS)
            if horizontalSizeClass == .compact {
                Text(L10n.Login.welcomeBack)
                    .type(.headline2)
                    .accessibilityAddTraits(.isHeader)
                LoginServerCard(branding: store.branding, host: store.host, serverURL: serverURL)
            } else {
                serverHeading
            }
        #else
            serverHeading
        #endif
    }

    private var serverHeading: some View {
        LoginServerHeading(branding: store.branding, host: store.host, serverURL: serverURL) {
            store.send(.backButtonTapped)
        }
    }

    private var serverURL: URL? {
        LoginFormFeature.normalizedURL(scheme: store.scheme, host: store.host)
    }

    @ViewBuilder
    private func labeled(_ label: String, @ViewBuilder field: () -> some View) -> some View {
        if horizontalSizeClass == .compact {
            VStack(alignment: .leading, spacing: .space8) {
                DSFieldLabel(label, uppercased: false)
                    .accessibilityHidden(true)
                field()
            }
        } else {
            field()
        }
    }

    @ViewBuilder
    private var errorNote: some View {
        if let errorMessage = displayedErrorMessage, !errorMessage.isEmpty {
            DSNote(errorMessage, kind: .error)
                .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }

    private var isLocalEnabled: Bool {
        store.authStatus?.isLocalEnabled == true
    }

    private var identifierField: some View {
        DSFieldContainer(
            label: L10n.Login.identifierField,
            shakeTrigger: identifierShakeTrigger,
            isInvalid: isIdentifierFieldInvalid,
            isFocused: focusedField == .identifier
        ) {
            // Native `prompt:` rather than a ZStack placeholder overlay: a sibling view stacked
            // on the field is a documented AutoFill target resolution hazard.
            TextField(
                text: Binding(get: { store.identifier }, set: { store.send(.identifierChanged($0)) }),
                // `verbatim` so the email shaped placeholder isn't markdown/link inferred (iOS 18
                // renders an inferred email as a blue link, ignoring the prompt's own color).
                prompt: Text(verbatim: Constants.identifierPrompt).foregroundStyle(Color.secondaryText)
            ) {
                EmptyView()
            }
            .textFieldStyle(.plain)
            .type(.body1(.regular))
            .tint(Color.accent)
            .textContentType(.username)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .accessibilityLabel(L10n.Login.identifierField)
            .accessibilityIdentifier(AccessibilityIdentifiers.Login.identifierField)
            .focused($focusedField, equals: .identifier)
            .submitLabel(.next)
            .onSubmit { focusedField = .password }
            .task {
                try? await DSMotion.waitForStep(Constants.identifierAutoFocusDelay)
                guard !Task.isCancelled else { return }
                focusedField = store.identifier.isEmpty ? .identifier : .password
            }
        }
    }

    private var passwordField: some View {
        DSFieldContainer(
            label: L10n.Login.passwordField,
            shakeTrigger: passwordShakeTrigger,
            isInvalid: isPasswordFieldInvalid,
            isFocused: focusedField == .password
        ) {
            HStack(spacing: .space8) {
                // Both fields stay mounted at all times: swapping SecureField/TextField in and
                // out via `if/else` tears down and rebuilds the underlying text input on every
                // reveal toggle, which drops the AutoFill session iOS (and any password manager)
                // had going for it. Toggling opacity and hit testing instead keeps one stable
                // field identity so AutoFill keeps working across a visibility toggle.
                ZStack(alignment: .leading) {
                    SecureField(
                        text: Binding(get: { store.password }, set: { store.send(.passwordChanged($0)) }),
                        prompt: Text(Constants.maskedPasswordPlaceholder).foregroundColor(Color.secondaryText)
                    ) {
                        EmptyView()
                    }
                    .opacity(store.isPasswordVisible ? 0 : 1)
                    .allowsHitTesting(!store.isPasswordVisible)
                    .accessibilityHidden(store.isPasswordVisible)
                    .accessibilityLabel(L10n.Login.passwordField)
                    .accessibilityIdentifier(AccessibilityIdentifiers.Login.passwordField)
                    // Only the field currently on screen may claim `.password`; both fields
                    // staying mounted with the same content type makes AutoFill's
                    // username/password pairing ambiguous and it silently declines to fill
                    // either (this is what broke password manager AutoFill).
                    .textContentType(store.isPasswordVisible ? nil : .password)

                    TextField(
                        text: Binding(get: { store.password }, set: { store.send(.passwordChanged($0)) }),
                        prompt: Text(Constants.maskedPasswordPlaceholder).foregroundColor(Color.secondaryText)
                    ) {
                        EmptyView()
                    }
                    .opacity(store.isPasswordVisible ? 1 : 0)
                    .allowsHitTesting(store.isPasswordVisible)
                    .accessibilityHidden(!store.isPasswordVisible)
                    .accessibilityLabel(L10n.Login.passwordField)
                    .accessibilityIdentifier(AccessibilityIdentifiers.Login.passwordFieldVisible)
                    .textContentType(store.isPasswordVisible ? .password : nil)
                }
                .textFieldStyle(.plain)
                .type(.body1(.regular))
                .tint(Color.accent)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .focused($focusedField, equals: .password)
                #if os(macOS)
                    .macAccentCaret(isFocused: focusedField == .password, isRevealed: store.isPasswordVisible)
                #endif
                    .submitLabel(.go)
                    .onSubmit {
                        guard isSubmitLocalEnabled, store.submitPhase == .idle else { return }
                        submit(.continueButtonTapped)
                    }

                if focusedField == .password {
                    Button {
                        store.send(.togglePasswordVisibility)
                    } label: {
                        (store.isPasswordVisible ? IconKit.eyeSlash : IconKit.eye)
                            .resizable()
                            .scaledToFit()
                            .frame(width: .size20, height: .size20)
                            .foregroundStyle(Color.secondaryText)
                            .frame(minWidth: .size44, minHeight: .size44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(DSPressableButtonStyle())
                    .accessibilityLabel(store.isPasswordVisible ? L10n.Login.hidePassword : L10n.Login.showPassword)
                    .transition(.opacity)
                }
            }
            .animation(DSMotion.quickFade, value: focusedField)
        }
    }

    private var continueButton: some View {
        let phase = store.submitPhase
        let isCollapsed = phase != .idle
        return DSAnimatedButton(
            phase: phase,
            isCollapsed: isCollapsed,
            // `.primary` (accent) through success too, so the circle `AppView` grows out of
            // the collapsed button reads as the same object flooding the screen.
            style: phase == .failure ? .failure : .primary,
            size: .medium,
            isHitEnabled: !isCollapsed,
            action: { submit(.continueButtonTapped) }
        ) {
            ZStack {
                switch phase {
                case .idle:
                    Text(L10n.Login.submit)
                        .type(.label3)
                        .foregroundStyle(Color.onAccent)
                case .submitting:
                    DSSpinner(color: .onAccent)
                case .success:
                    IconKit.checkmark
                        .resizable()
                        .frame(width: Constants.checkmarkSize, height: Constants.checkmarkSize)
                        .foregroundStyle(Color.onAccent)
                        .bold()
                case .failure:
                    IconKit.close
                        .resizable()
                        .frame(width: Constants.checkmarkSize, height: Constants.checkmarkSize)
                        .foregroundStyle(.white)
                        .bold()
                }
            }
        }
        .disabled(!isSubmitLocalEnabled && phase == .idle)
        .accessibilityIdentifier(AccessibilityIdentifiers.Login.submitButton)
        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .named(LoginCoordinateSpace.root)) }) { newFrame in
            if newFrame != .zero {
                submitButtonRect = newFrame
            }
        }
        .animation(DSMotion.quickFade, value: isSubmitLocalEnabled)
    }

    private var isSSOOnly: Bool {
        !isLocalEnabled
    }

    private var isSubmitLocalEnabled: Bool {
        !store.identifier.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !store.password.isEmpty
    }

    /// Drops the keyboard first, so its reflow doesn't shift the button mid collapse, and for
    /// SSO so it doesn't stay up behind the web sign in sheet.
    private func submit(_ action: LoginFormFeature.Action) {
        let wasFocused = focusedField != nil
        focusedField = nil
        LoginKeyboard.send(action, to: store, afterDismissing: wasFocused)
    }
}

@MainActor
private func credentialsPreview(local: Bool, sso: Bool, error: String? = nil) -> some View {
    LoginCredentialsPage(
        store: Store(
            initialState: LoginFormFeature.State(
                currentPage: .credentials,
                connectionPhase: .success,
                host: "nextexplorer.example.com",
                authStatus: AuthStatus(localEnabled: local, oidcEnabled: sso)
            )
        ) { LoginFormFeature() },
        horizontalSizeClass: .compact,
        identifierShakeTrigger: 0,
        passwordShakeTrigger: 0,
        isIdentifierFieldInvalid: error != nil,
        isPasswordFieldInvalid: error != nil,
        displayedErrorMessage: error,
        submitButtonRect: .constant(.zero),
        ssoButtonRect: .constant(.zero)
    )
}

#Preview("Password") {
    credentialsPreview(local: true, sso: false)
}

#Preview("Password and SSO") {
    credentialsPreview(local: true, sso: true)
}

#Preview("SSO only") {
    credentialsPreview(local: false, sso: true)
}

#Preview("Error") {
    credentialsPreview(local: true, sso: false, error: L10n.Login.portHint)
}
