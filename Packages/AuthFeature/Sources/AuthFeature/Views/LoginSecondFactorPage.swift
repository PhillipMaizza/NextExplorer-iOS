import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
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
    var isEmbedded = false
    var presentation = LoginPresentation.firstLaunch
    @FocusState private var isCodeFocused: Bool

    private enum Constants {
        static let autoFocusDelay: Duration = .seconds(0.4)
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

    private var isSubmitEnabled: Bool {
        !store.code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && store.submitPhase == .idle
    }

    var body: some View {
        LoginPageScroll(isEmbedded: isEmbedded || dialogCancel != nil, horizontalSizeClass: horizontalSizeClass) {
            VStack(alignment: .leading, spacing: dialogCancel == nil ? Constants.spacing : FormSheetMetrics.spacing) {
                heading
                codeInput
                if let dialogCancel {
                    errorNote
                    codeModeButton
                    DialogButtons(
                        confirmTitle: L10n.Login.codeSubmit,
                        isConfirmEnabled: isSubmitEnabled,
                        isWorking: store.submitPhase == .submitting,
                        confirmIdentifier: AccessibilityIdentifiers.Login.codeSubmitButton,
                        onCancel: dialogCancel,
                        onConfirm: { store.send(.codeSubmitButtonTapped) }
                    )
                } else {
                    pageControls
                }
            }
            .frame(maxWidth: .infinity)
            .padding(dialogCancel == nil ? pageInsets : EdgeInsets())
            .animation(DSMotion.appear, value: store.codeMode)
            .animation(DSMotion.appear, value: store.isSignInLogOffered)
        }
        .task(id: store.codeMode) {
            isCodeFocused = false
            try? await DSMotion.waitForStep(Constants.autoFocusDelay)
            guard !Task.isCancelled else { return }
            isCodeFocused = true
        }
        // The keyboard leaves before the button collapses, so the button is where the flood starts,
        // and comes back once a failed check has settled so the next attempt needs no extra tap.
        .onChange(of: store.submitPhase) { _, phase in
            switch phase {
            case .submitting: isCodeFocused = false
            case .idle: isCodeFocused = true
            case .success, .failure: break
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
            if horizontalSizeClass == .compact {
                if store.codeMode == .recovery {
                    codeModeButton
                        .transition(.opacity)
                }
                Spacer(minLength: .zero)
                if store.codeMode == .authenticator {
                    DSInfoCard(
                        title: L10n.Login.lostPhoneTitle,
                        message: L10n.Login.lostPhoneMessage,
                        icon: IconKit.key,
                        actionTitle: L10n.Login.codeUseRecovery
                    ) {
                        store.send(.toggleCodeModeTapped)
                    }
                    .accessibilityIdentifier(AccessibilityIdentifiers.Login.codeModeButton)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
                if store.isSignInLogOffered {
                    LoginDiagnosticsButton(diagnostics: store.diagnostics, isRow: true)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            } else {
                codeModeButton
            }
        #endif
    }

    private var pageInsets: EdgeInsets {
        EdgeInsets(
            top: Constants.topPadding,
            leading: Constants.horizontalPadding,
            bottom: Constants.bottomPadding,
            trailing: Constants.horizontalPadding
        )
    }

    private var dialogCancel: (() -> Void)? {
        isEmbedded ? nil : presentation.dialogCancel(horizontalSizeClass)
    }

    @ViewBuilder
    private var heading: some View {
        if dialogCancel != nil {
            DialogHeading(title: L10n.Login.codeTitle, message: nil)
            serverHeading
            intro
        } else {
            pageHeading
        }
    }

    @ViewBuilder
    private var pageHeading: some View {
        #if os(iOS)
            if horizontalSizeClass == .compact {
                VStack(alignment: .leading, spacing: .space8) {
                    Text(L10n.Login.codeTitle)
                        .type(.headline2)
                        .accessibilityAddTraits(.isHeader)
                    intro
                }
            } else {
                serverHeading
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
            serverURL: LoginFormFeature.normalizedURL(scheme: store.scheme, host: store.host)
        ) {
            store.send(.secondFactorBackButtonTapped)
        }
    }

    private var intro: some View {
        Text(store.codeMode.intro)
            .type(.body2(.regular), style: .secondary)
            .fixedSize(horizontal: false, vertical: true)
            .contentTransition(.opacity)
    }

    @ViewBuilder
    private var errorNote: some View {
        if let errorMessage = displayedErrorMessage, !errorMessage.isEmpty {
            DSNote(errorMessage, kind: .error)
                .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }

    private var codeModeButton: some View {
        #if os(macOS)
            Button(store.codeMode.switchTitle) { store.send(.toggleCodeModeTapped) }
                .buttonStyle(.macDS(.tertiary, size: .small))
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier(AccessibilityIdentifiers.Login.codeModeButton)
        #else
            LoginLinkButton(title: store.codeMode.switchTitle) {
                store.send(.toggleCodeModeTapped)
            }
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier(AccessibilityIdentifiers.Login.codeModeButton)
        #endif
    }

    private var codeBinding: Binding<String> {
        Binding(get: { store.code }, set: { store.send(.codeChanged($0)) })
    }

    @ViewBuilder
    private var codeInput: some View {
        switch store.codeMode {
        case .authenticator:
            DSCodeBoxes(
                code: codeBinding,
                isFocused: $isCodeFocused,
                length: LoginFormFeature.authenticatorCodeLength,
                isInvalid: store.errorMessage != nil,
                accessibilityLabel: L10n.Login.codeField,
                accessibilityIdentifier: AccessibilityIdentifiers.Login.codeField,
                alignment: .center
            )
            .transition(.opacity)
        case .recovery:
            DSFieldContainer(label: L10n.Login.codeField, isFocused: isCodeFocused) {
                TextField(
                    text: codeBinding,
                    prompt: Text(verbatim: Constants.recoveryCodePlaceholder).foregroundStyle(Color.secondaryText)
                ) {
                    EmptyView()
                }
                .textFieldStyle(.plain)
                .type(.body1(.regular))
                .tint(Color.accent)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.go)
                .onSubmit { store.send(.codeSubmitButtonTapped) }
                .focused($isCodeFocused)
                .accessibilityLabel(L10n.Login.codeField)
                .accessibilityIdentifier(AccessibilityIdentifiers.Login.codeField)
            }
            .transition(.opacity)
        }
    }

    private var verifyButton: some View {
        let phase = store.submitPhase
        let isCollapsed = phase != .idle
        return DSAnimatedButton(
            phase: phase,
            isCollapsed: isCollapsed,
            style: phase.buttonStyle,
            size: .medium,
            isHitEnabled: !isCollapsed,
            action: { store.send(.codeSubmitButtonTapped) }
        ) {
            LoginPhaseGlyph(glyph: phase.glyph, idleTitle: L10n.Login.codeSubmit, successColor: .onAccent)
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
        static let host = "192.168.1.187:3663"
        static let sampleCode = "123456"
        static let sampleRecoveryCode = "2HSMP-G9ZSJ"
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
    }

    #Preview("Empty") {
        previewPage(LoginFormFeature.State(currentPage: .secondFactor, scheme: .http, host: PreviewConstants.host))
    }

    #Preview("Code typed") {
        previewPage(LoginFormFeature.State(
            currentPage: .secondFactor, scheme: .http, host: PreviewConstants.host, code: PreviewConstants.sampleCode
        ))
    }

    #Preview("Verifying") {
        previewPage(LoginFormFeature.State(
            currentPage: .secondFactor, scheme: .http, host: PreviewConstants.host,
            code: PreviewConstants.sampleCode, submitPhase: .submitting
        ))
    }

    #Preview("Wrong code") {
        var diagnostics = LoginDiagnostics()
        diagnostics.record("code: code rejected by the server", isProblem: true, at: .distantPast)
        var state = LoginFormFeature.State(
            currentPage: .secondFactor, scheme: .http, host: PreviewConstants.host,
            code: PreviewConstants.sampleCode, submitPhase: .failure, errorMessage: L10n.Login.errorInvalidCode
        )
        state.diagnostics = diagnostics
        return previewPage(state)
    }

    #Preview("Recovery code") {
        previewPage(LoginFormFeature.State(
            currentPage: .secondFactor, scheme: .http, host: PreviewConstants.host,
            code: PreviewConstants.sampleRecoveryCode, codeMode: .recovery
        ))
    }

    #Preview("Regular width") {
        previewPage(
            LoginFormFeature.State(currentPage: .secondFactor, scheme: .http, host: PreviewConstants.host),
            sizeClass: .regular
        )
    }
#endif
