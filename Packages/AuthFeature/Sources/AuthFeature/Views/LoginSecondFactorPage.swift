import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SampleData
import SwiftUI

/// The step after a right password on an account that asks for a code: the authenticator code or
/// one recovery code, sent as typed. The shape is never checked here, the server decides.
struct LoginSecondFactorPage: View {
    @Bindable var store: StoreOf<LoginFormFeature>
    let horizontalSizeClass: UserInterfaceSizeClass?
    let displayedErrorMessage: String?
    /// The Verify button's rect in the sign in space, so the accent flood after a successful code
    /// grows out of this button's center, as it does from "Log In" on the password page.
    @Binding var submitButtonRect: CGRect
    var locked: LockedSignIn?
    var presentation = LoginPresentation.firstLaunch
    @FocusState private var isCodeFocused: Bool
    @Environment(\.screen) private var screen

    private enum Constants {
        static let recoveryCodePlaceholder = "XXXXX-XXXXX"
        #if os(macOS)
            static let spacing: CGFloat = .space24
            static let horizontalPadding: CGFloat = .space16
            static let topPadding: CGFloat = .space16
            static let bottomPadding: CGFloat = .zero
        #else
            static let spacing: CGFloat = .space24
            static let horizontalPadding: CGFloat = .space24
            static let topPadding: CGFloat = .space32
            static let bottomPadding: CGFloat = .space24
        #endif
    }

    private var secondFactor: StoreOf<SecondFactorFeature> {
        store.scope(state: \.secondFactor, action: \.secondFactor)
    }

    private var isSubmitEnabled: Bool {
        secondFactor.canSubmit
    }

    var body: some View {
        LoginPageScroll(isEmbedded: locked != nil || dialogCancel != nil, horizontalSizeClass: horizontalSizeClass) {
            VStack(alignment: .leading, spacing: dialogCancel == nil ? Constants.spacing : FormSheetMetrics.spacing) {
                heading
                codeInput
                if let dialogCancel {
                    errorNote
                    codeModeButton
                    DialogButtons(
                        confirmTitle: L10n.Login.codeSubmit,
                        isConfirmEnabled: isSubmitEnabled,
                        isWorking: secondFactor.phase == .submitting,
                        confirmIdentifier: AccessibilityIdentifiers.Login.codeSubmitButton,
                        onCancel: dialogCancel,
                        onConfirm: { store.send(.secondFactor(.codeSubmitButtonTapped)) }
                    )
                } else {
                    pageControls
                }
            }
            .frame(maxWidth: .infinity)
            .padding(dialogCancel == nil ? pageInsets : EdgeInsets())
            .animation(DSMotion.appear, value: secondFactor.codeMode)
            .animation(DSMotion.appear, value: store.isSignInLogOffered)
        }
        .onChange(of: secondFactor.isCodeFocused) { _, isFocused in isCodeFocused = isFocused }
        .onChange(of: isCodeFocused) { _, isFocused in secondFactor.isCodeFocused = isFocused }
        .task(id: secondFactor.codeMode) { store.send(.secondFactor(.focusRequested)) }
        // The keyboard leaves before the button collapses, so the button is where the flood starts,
        // and comes back once a failed check has settled so the next attempt needs no extra tap.
        .onChange(of: secondFactor.phase) { _, phase in
            switch phase {
            case .submitting: isCodeFocused = false
            case .idle: isCodeFocused = true
            case .success, .codeRequired, .failure: break
            }
        }
    }

    @ViewBuilder
    private var pageControls: some View {
        #if os(macOS)
            errorNote
            verifyButton
            codeModeButton
        #else
            errorNote
            verifyButton
            codeModeButton
            if horizontalSizeClass == .compact {
                Spacer(minLength: .zero)
                if store.isSignInLogOffered, secondFactor.codeMode == .authenticator {
                    LoginDiagnosticsButton(isRow: true) { store.send(.diagnosticsButtonTapped) }
                        .transition(.dsSlide(from: .bottom))
                }
                if secondFactor.codeMode == .recovery {
                    lostCodesNote
                }
            }
        #endif
    }

    #if os(iOS)
        private var lostCodesNote: some View {
            DSNote(L10n.Login.lostCodesHint, kind: .info)
        }
    #endif

    private var pageInsets: EdgeInsets {
        EdgeInsets(
            top: Constants.topPadding,
            leading: Constants.horizontalPadding,
            bottom: Constants.bottomPadding,
            trailing: Constants.horizontalPadding
        )
    }

    private var dialogCancel: (() -> Void)? {
        locked == nil ? presentation.dialogCancel(horizontalSizeClass) : nil
    }

    @ViewBuilder
    private var heading: some View {
        if dialogCancel != nil {
            DialogHeading(title: secondFactor.codeMode.title, message: nil)
            serverHeading
            intro
        } else {
            pageHeading
        }
    }

    @ViewBuilder
    private var pageHeading: some View {
        #if os(iOS)
            if screen.usesPadDesign {
                serverHeading
                intro
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            } else if let locked {
                LockSignInHeader(locked: locked)
                intro
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
        #else
            serverHeading
            intro
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        #endif
    }

    private var serverHeading: some View {
        LoginServerHeading(
            branding: store.branding,
            host: store.host,
            logoImageData: store.logoImageData
        ) {
            store.send(.secondFactorBackButtonTapped)
        }
    }

    private var intro: some View {
        Text(secondFactor.codeMode.intro)
            .type(.body2(.regular), style: .secondary)
            .fixedSize(horizontal: false, vertical: true)
            .contentTransition(.opacity)
    }

    @ViewBuilder
    private var errorNote: some View {
        if let errorMessage = displayedErrorMessage, !errorMessage.isEmpty {
            DSNote(errorMessage, kind: .error)
                .transition(.dsSlide(from: .top))
        }
    }

    @ViewBuilder
    private var codeModeButton: some View {
        #if os(macOS)
            Button(secondFactor.codeMode.switchTitle) { store.send(.secondFactor(.toggleCodeModeButtonTapped)) }
                .buttonStyle(.ds(.tertiary, size: .small))
                .disabled(secondFactor.phase != .idle)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier(AccessibilityIdentifiers.Login.codeModeButton)
        #else
            LoginLinkButton(title: secondFactor.codeMode.switchTitle, style: .custom(.accentText)) {
                store.send(.secondFactor(.toggleCodeModeButtonTapped))
            }
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier(AccessibilityIdentifiers.Login.codeModeButton)
            .disabled(secondFactor.phase != .idle)
            if secondFactor.codeMode == .recovery, horizontalSizeClass != .compact {
                lostCodesNote
            }
        #endif
    }

    @ViewBuilder
    private var codeInput: some View {
        switch secondFactor.codeMode {
        case .authenticator:
            DSCodeBoxes(
                code: Bindable(secondFactor).code,
                isFocused: $isCodeFocused,
                length: CredentialRules.authenticatorCodeLength,
                isInvalid: store.errorMessage != nil,
                accessibilityLabel: L10n.Login.codeField,
                accessibilityIdentifier: AccessibilityIdentifiers.Login.codeField,
                alignment: .center
            )
            .transition(.opacity)
        case .recovery:
            DSFieldContainer(label: L10n.Login.codeField, isFocused: isCodeFocused) {
                TextField(
                    text: Bindable(secondFactor).code,
                    prompt: Text(verbatim: Constants.recoveryCodePlaceholder).foregroundStyle(Color.tertiaryText)
                ) {
                    EmptyView()
                }
                .textFieldStyle(.plain)
                .multilineTextAlignment(.center)
                .type(.body1(.regular))
                .tint(Color.accent)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.go)
                .onSubmit { store.send(.secondFactor(.codeSubmitButtonTapped)) }
                .focused($isCodeFocused)
                .accessibilityLabel(L10n.Login.codeField)
                .accessibilityIdentifier(AccessibilityIdentifiers.Login.codeField)
            }
            .transition(.opacity)
        }
    }

    private var verifyButton: some View {
        let phase = secondFactor.phase
        let isCollapsed = phase == .success
        return DSAnimatedButton(
            phase: phase,
            isCollapsed: isCollapsed,
            style: phase.buttonStyle,
            size: .medium,
            action: { store.send(.secondFactor(.codeSubmitButtonTapped)) }
        ) {
            LoginPhaseGlyph(glyph: phase.glyph, idleTitle: L10n.Login.codeSubmit, successColor: .white)
        }
        .disabled(!isSubmitEnabled && phase == .idle)
        .accessibilityIdentifier(AccessibilityIdentifiers.Login.codeSubmitButton)
        // The phase rides along so the rect is measured again at every phase change. The page slides
        // in from the side, and a rect taken mid slide would otherwise never be corrected, because
        // nothing later moves the button: the flood would grow from off center.
        .onGeometryChange(
            for: MeasuredButton.self,
            of: { MeasuredButton(rect: $0.frame(in: .named(LoginCoordinateSpace.root)), phase: phase) }
        ) { measured in
            if measured.rect != .zero {
                submitButtonRect = measured.rect
            }
        }
    }

    private struct MeasuredButton: Equatable {
        let rect: CGRect
        let phase: LoginFormFeature.SubmitPhase
    }
}

#if DEBUG
    private enum PreviewConstants {
        static let host = "192.168.1.50:3663"
        static let sampleCode = "123456"
        static let sampleRecoveryCode = SampleSecret.recoveryCode
    }

    @MainActor
    private func previewPage(
        _ state: LoginFormFeature.State,
        sizeClass: UserInterfaceSizeClass = .compact
    ) -> some View {
        LoginSecondFactorPage(
            store: Store(initialState: state) { LoginFormFeature() },
            horizontalSizeClass: sizeClass,
            displayedErrorMessage: state.errorMessage,
            submitButtonRect: .constant(.zero)
        )
        .environment(\.screen, sizeClass == .regular ? .padPortrait : .phone)
    }

    #Preview("Empty") {
        previewPage(LoginFormFeature.State(currentPage: .secondFactor, scheme: .http, host: PreviewConstants.host))
    }

    #Preview("Code typed") {
        previewPage(LoginFormFeature.State(
            currentPage: .secondFactor, scheme: .http, host: PreviewConstants.host,
            secondFactor: .init(code: PreviewConstants.sampleCode)
        ))
    }

    #Preview("Verifying") {
        previewPage(LoginFormFeature.State(
            currentPage: .secondFactor, scheme: .http, host: PreviewConstants.host,
            secondFactor: .init(code: PreviewConstants.sampleCode, phase: .submitting)
        ))
    }

    #Preview("Wrong code") {
        var diagnostics = LoginDiagnostics()
        diagnostics.record("code: code rejected by the server", isProblem: true, at: .distantPast)
        var state = LoginFormFeature.State(
            currentPage: .secondFactor, scheme: .http, host: PreviewConstants.host,
            secondFactor: .init(code: PreviewConstants.sampleCode, phase: .failure),
            errorMessage: L10n.Login.errorInvalidCode
        )
        state.diagnostics = diagnostics
        return previewPage(state)
    }

    #Preview("Recovery code") {
        previewPage(LoginFormFeature.State(
            currentPage: .secondFactor, scheme: .http, host: PreviewConstants.host,
            secondFactor: .init(code: PreviewConstants.sampleRecoveryCode, codeMode: .recovery)
        ))
    }

    #Preview("Regular width") {
        previewPage(
            LoginFormFeature.State(currentPage: .secondFactor, scheme: .http, host: PreviewConstants.host),
            sizeClass: .regular
        )
    }
#endif
