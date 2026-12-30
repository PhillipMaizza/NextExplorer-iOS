import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SampleData
import SwiftUI

private enum Metrics {
    static let spacing: CGFloat = .space16
    #if os(iOS)
        static let qrSize: CGFloat = 148
    #else
        static let qrSize: CGFloat = 108
    #endif
    static let codeColumns = 2
}

public struct RegularTwoFactorSheet: View {
    @Bindable var store: StoreOf<TwoFactorFeature>
    let onClose: () -> Void

    public init(store: StoreOf<TwoFactorFeature>, onClose: @escaping () -> Void) {
        self.store = store
        self.onClose = onClose
    }

    @FocusState private var isCodeFocused: Bool

    public var body: some View {
        VStack(alignment: .leading, spacing: Metrics.spacing) {
            if store.phase != .off, store.phase != .loading {
                DialogHeading(
                    title: store.passwordPrompt?.action.title ?? L10n.TwoFactor.navigationTitle,
                    message: store.passwordPrompt?.action.message
                )
            }
            ZStack(alignment: .topLeading) {
                content
            }
            if !store.isEnrolling {
                errorNote
            }
            buttons
        }
        .dialogPadding()
        .frame(width: .dialogWidthLarge)
        .fittedSheetHeight()
        .regularSheetSurface()
        .presentationSizing(.fitted)
        .interactiveDismissDisabled(store.isWorking)
        .animation(DSMotion.stateFade, value: store.phase)
        .animation(DSMotion.stateFade, value: store.passwordPrompt?.action)
        .task { store.send(.task) }
    }

    @ViewBuilder
    private var content: some View {
        switch store.phase {
        case .loading:
            offGuide
                .redacted(reason: .placeholder)
                .glowsWhenRedacted()
        case let .failed(message):
            DSNote(message, kind: .error)
        case .off:
            offGuide
        case let .on(recoveryCodesLeft):
            if store.passwordPrompt == nil {
                manageCards(recoveryCodesLeft: recoveryCodesLeft)
            } else {
                passwordField
            }
        case let .enrolling(setup):
            enrollment(setup)
        case let .showingRecoveryCodes(codes):
            recoveryCodes(codes)
        }
    }

    @ViewBuilder
    private var buttons: some View {
        switch store.phase {
        case .loading:
            DialogButtons(
                confirmTitle: store.phase.confirmTitle,
                cancelTitle: store.phase.cancelTitle,
                onCancel: onClose
            ) {}
        case .failed:
            DialogButtons(
                confirmTitle: store.phase.confirmTitle,
                cancelTitle: store.phase.cancelTitle,
                onCancel: onClose
            ) { store.send(.retryButtonTapped) }
        case .off:
            DialogButtons(
                confirmTitle: store.phase.confirmTitle,
                isWorking: store.isWorking,
                cancelTitle: store.phase.cancelTitle,
                onCancel: onClose
            ) { store.send(.turnOnButtonTapped) }
        case .on:
            if let prompt = store.passwordPrompt {
                passwordButtons(prompt)
            } else {
                DialogButtons(
                    confirmTitle: store.phase.confirmTitle,
                    cancelTitle: store.phase.cancelTitle,
                    onCancel: onClose,
                    onConfirm: onClose
                )
            }
        case .enrolling:
            DialogButtons(
                confirmTitle: L10n.TwoFactor.confirmButton,
                isConfirmEnabled: store.code.count == CredentialRules.authenticatorCodeLength,
                isWorking: store.isWorking,
                isCancelEnabled: !store.isWorking,
                onCancel: { store.send(.cancelSetupButtonTapped) }
            ) { store.send(.confirmButtonTapped) }
        case let .showingRecoveryCodes(codes):
            let text = codes.joined(separator: "\n")
            ViewThatFits(in: .horizontal) {
                HStack(spacing: .space8) {
                    copyAndShareButtons(text)
                    Spacer(minLength: .space8)
                    recoveryDoneButton()
                }
                VStack(spacing: .space8) {
                    HStack(spacing: .space8) { copyAndShareButtons(text, maxWidth: .infinity) }
                    recoveryDoneButton(maxWidth: .infinity)
                }
            }
            .padding(.top, FormSheetMetrics.buttonsTop)
        }
    }

    @ViewBuilder
    private func copyAndShareButtons(_ text: String, maxWidth: CGFloat? = nil) -> some View {
        Button { PlatformPasteboard.copySecret(text) } label: {
            Text(L10n.TwoFactor.copyCodesButton).frame(maxWidth: maxWidth)
        }
        .buttonStyle(.ds(.secondary, size: FormSheetMetrics.buttonSize))
        ShareLink(item: text) { Text(L10n.TwoFactor.shareCodesButton).frame(maxWidth: maxWidth) }
            .buttonStyle(.ds(.secondary, size: FormSheetMetrics.buttonSize))
    }

    private func recoveryDoneButton(maxWidth: CGFloat? = nil) -> some View {
        Button { store.send(.recoveryCodesDoneButtonTapped) } label: {
            Text(L10n.TwoFactor.recoveryDoneButton).frame(maxWidth: maxWidth)
        }
        .buttonStyle(.ds(.primary, size: FormSheetMetrics.buttonSize))
        .keyboardShortcut(.defaultAction)
    }

    @ViewBuilder
    private var errorNote: some View {
        if let error = store.errorMessage {
            DSNote(error, kind: .error)
                .regularDialogReveal()
        }
    }

    private var offGuide: some View {
        VStack(spacing: .space16) {
            EmptyGuideTile(icon: IconKit.twoFactor)
            VStack(spacing: .space8) {
                Text(L10n.TwoFactor.addStepTitle)
                    .type(.headline3, style: .primaryOnSurface)
                    .accessibilityAddTraits(.isHeader)
                GuideBody(L10n.TwoFactor.offIntro)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, .space8)
    }

    private func manageCards(recoveryCodesLeft: Int) -> some View {
        VStack(alignment: .leading, spacing: Metrics.spacing) {
            DSNote(L10n.TwoFactor.onTitle, kind: .success)
            if recoveryCodesLeft <= TwoFactorFeature.lowRecoveryCodes {
                DSNote(
                    L10n.TwoFactor.lowCodesHint,
                    kind: .warning,
                    title: L10n.TwoFactor.lowCodes(recoveryCodesLeft)
                )
            }
            FormGroup {
                FormRow(L10n.TwoFactor.recoveryCodesLeft(recoveryCodesLeft)) {
                    Button(L10n.TwoFactor.newCodesButton) { store.send(.newRecoveryCodesButtonTapped) }
                        .buttonStyle(.ds(.secondary, size: .small))
                }
                FormRow(L10n.TwoFactor.navigationTitle) {
                    Button(L10n.TwoFactor.turnOffButton, role: .destructive) { store.send(.turnOffButtonTapped) }
                        .buttonStyle(.ds(.secondary, size: .small))
                }
            }
            .type(.body2(.regular))
            .disabled(store.isWorking)
        }
    }

    private func enrollment(_ setup: TwoFactorSetup) -> some View {
        VStack(alignment: .leading, spacing: Metrics.spacing) {
            card {
                TwoFactorStepTitle(1, L10n.TwoFactor.stepAddKey)
                HStack(spacing: .space16) {
                    QRCodeView(
                        png: store.qrCodePNG,
                        accessibilityLabel: L10n.TwoFactor.qrAccessibilityLabel,
                        size: Metrics.qrSize
                    )
                    VStack(alignment: .leading, spacing: .space8) {
                        Text(L10n.TwoFactor.keyLabel).type(.body3(.semibold), style: .secondary)
                        CopyField(setup.secret, copyLabel: L10n.TwoFactor.copyKeyAccessibilityLabel) {
                            PlatformPasteboard.copySecret(setup.secret)
                        }
                        if let url = setup.authenticatorURL {
                            Link(L10n.TwoFactor.openAppButton, destination: url)
                                .buttonStyle(.ds(.secondary, width: .full))
                        }
                    }
                }
            }
            card {
                TwoFactorStepTitle(2, L10n.TwoFactor.stepEnterCode)
                DSCodeBoxes(
                    code: $store.code.sending(\.codeChanged),
                    isFocused: $isCodeFocused,
                    length: CredentialRules.authenticatorCodeLength,
                    isInvalid: store.errorMessage != nil,
                    accessibilityLabel: L10n.TwoFactor.codeAccessibilityLabel,
                    accessibilityIdentifier: AccessibilityIdentifiers.Settings.twoFactorCodeField,
                    alignment: .leading
                )
                .onAppear { isCodeFocused = true }
                errorNote
            }
        }
    }

    private func recoveryCodes(_ codes: [String]) -> some View {
        VStack(alignment: .leading, spacing: Metrics.spacing) {
            DSNote(L10n.TwoFactor.recoveryIntro, kind: .info, title: L10n.TwoFactor.recoveryTitle)
            card {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: Metrics.codeColumns),
                    spacing: .space12
                ) {
                    ForEach(codes, id: \.self) { code in
                        Text(code)
                            .type(.body2(.regular))
                            .monospaced()
                            .textSelection(.enabled)
                    }
                }
            }
        }
    }

    private func card(@ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: .space12, content: content)
            .padding(.space16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .regularGroupedRows()
    }

    private var passwordField: some View {
        FormSheetFields(layout: .platformDefault) {
            FormSheetRow(L10n.TwoFactor.passwordField) {
                DSSecureField(
                    L10n.TwoFactor.passwordField,
                    text: $store.promptPassword
                )
                .textContentType(.password)
            }
        }
    }

    private func passwordButtons(_ prompt: TwoFactorFeature.PasswordPrompt) -> some View {
        HStack(spacing: .space8) {
            Spacer()
            if store.isWorking {
                DSSpinner(size: .small)
            }
            Button(L10n.Common.cancel) { store.send(.passwordPromptCancelled) }
                .buttonStyle(.ds(.secondary, size: FormSheetMetrics.buttonSize))
                .keyboardShortcut(.cancelAction)
                .disabled(store.isWorking)
            Button(prompt.action.confirmTitle) { store.send(.passwordPromptConfirmed) }
                .buttonStyle(.ds(prompt.action.confirmStyle, size: FormSheetMetrics.buttonSize))
                .keyboardShortcut(.defaultAction)
                .disabled(!store.isPasswordPromptConfirmEnabled || store.isWorking)
        }
    }
}

private enum PreviewFixtures {
    static let serverURL = SampleServer.url
    static let setup = TwoFactorSetup(
        secret: SampleSecret.totp,
        uri: "otpauth://totp/NextExplorer:alice?secret=JBSWY3DPEHPK3PXP&issuer=NextExplorer"
    )

    @MainActor
    static func sheet(
        _ phase: TwoFactorFeature.Phase,
        edit: (inout TwoFactorFeature.State) -> Void = { _ in }
    ) -> some View {
        var state = TwoFactorFeature.State(serverURL: serverURL, phase: phase)
        edit(&state)
        return RegularTwoFactorSheet(store: Store(initialState: state) { EmptyReducer() }, onClose: {})
            .background(Color.regularCard)
    }
}

#Preview("Loading") { PreviewFixtures.sheet(.loading) }
#Preview("Failed") { PreviewFixtures.sheet(.failed(SampleName.serverUnreachable)) }
#Preview("Off") { PreviewFixtures.sheet(.off) }
#Preview("On") { PreviewFixtures.sheet(.on(recoveryCodesLeft: 8)) }
#Preview("Enrolling") { PreviewFixtures.sheet(.enrolling(PreviewFixtures.setup)) }
#Preview("Enrolling, wrong code") {
    PreviewFixtures.sheet(.enrolling(PreviewFixtures.setup)) { $0.errorMessage = "That code didn't match." }
}

#Preview("Recovery codes") {
    PreviewFixtures.sheet(.showingRecoveryCodes([
        SampleSecret.recoveryCode, "K3QWE-7RTYU", "ABCDE-FGHJK", "MNPQR-STUVW",
        "XY234-56789", "ZZ2AA-3BB44", "CC5DD-6EE77", "FF8GG-9HH22",
    ]))
}

#Preview("Turn off, password") {
    PreviewFixtures.sheet(.on(recoveryCodesLeft: 8)) { $0.passwordPrompt = .init(action: .turnOff) }
}

#Preview("New codes, wrong password") {
    PreviewFixtures.sheet(.on(recoveryCodesLeft: 2)) {
        $0.passwordPrompt = .init(action: .newRecoveryCodes)
        $0.errorMessage = "Password is incorrect."
    }
}
