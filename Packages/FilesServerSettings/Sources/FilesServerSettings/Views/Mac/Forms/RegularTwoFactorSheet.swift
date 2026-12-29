import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SampleData
import SwiftUI

private enum Metrics {
    static let spacing: CGFloat = .space16
    static let statusTileSize: CGFloat = .size40
    static let statusIconSize: CGFloat = .size20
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
            DialogHeading(
                title: store.phase.title(prompt: store.passwordPrompt),
                message: store.phase.message(prompt: store.passwordPrompt)
            )
            ZStack(alignment: .topLeading) {
                content
            }
            if let error = store.errorMessage {
                DSNote(error, kind: .error)
                    .regularDialogReveal()
            }
            buttons
        }
        .padding(.space24)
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
            if let status = TwoFactorFeature.Phase.off.status {
                statusBox(status)
                    .redacted(reason: .placeholder)
                    .shimmersWhenRedacted()
            }
        case let .failed(message):
            DSNote(message, kind: .error)
        case .off:
            if let status = store.phase.status {
                statusBox(status)
            }
        case .on:
            if let prompt = store.passwordPrompt {
                passwordField(prompt)
            } else if let status = store.phase.status {
                statusBox(status)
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
                    secondaryTitle: L10n.TwoFactor.newCodesButton,
                    isSecondaryEnabled: !store.isWorking,
                    onSecondary: { store.send(.newRecoveryCodesButtonTapped) },
                    onCancel: onClose,
                    onConfirm: onClose
                ) {
                    Button(L10n.TwoFactor.turnOffButton, role: .destructive) { store.send(.turnOffButtonTapped) }
                        .buttonStyle(.ds(.secondary, size: FormSheetMetrics.buttonSize))
                        .disabled(store.isWorking)
                }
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
                    recoveryDoneButton()
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                VStack(spacing: .space8) {
                    HStack(spacing: .space8) { copyAndShareButtons(text, maxWidth: .infinity) }
                    recoveryDoneButton(maxWidth: .infinity)
                }
            }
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

    private func statusBox(_ status: TwoFactorFeature.Phase.Status) -> some View {
        HStack(alignment: .top, spacing: .space12) {
            IconKit.twoFactor
                .resizable()
                .scaledToFit()
                .frame(width: Metrics.statusIconSize, height: Metrics.statusIconSize)
                .foregroundStyle(status.tint)
                .frame(width: Metrics.statusTileSize, height: Metrics.statusTileSize)
                .background(RoundedRectangle(cornerRadius: .radiusControl, style: .continuous).fill(status.fill))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: .space4) {
                Text(status.title).type(.body2(.semibold))
                Text(status.detail)
                    .type(.body3(.regular), style: .secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: .zero)
        }
        .padding(.space16)
        .background(RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous).fill(Color.backgroundPrimary))
        .accessibilityElement(children: .combine)
    }

    private func enrollment(_ setup: TwoFactorSetup) -> some View {
        VStack(alignment: .leading, spacing: Metrics.spacing) {
            HStack(spacing: .space16) {
                QRCodeView(
                    png: store.qrCodePNG,
                    accessibilityLabel: L10n.TwoFactor.qrAccessibilityLabel,
                    size: Metrics.qrSize
                )
                VStack(alignment: .leading, spacing: .space4) {
                    Text(L10n.TwoFactor.keyLabel).type(.body3(.semibold), style: .secondary)
                    CopyField(setup.secret, copyLabel: L10n.TwoFactor.copyKeyAccessibilityLabel) {
                        PlatformPasteboard.copySecret(setup.secret)
                    }
                }
            }
            DSCodeBoxes(
                code: $store.code.sending(\.codeChanged),
                isFocused: $isCodeFocused,
                length: CredentialRules.authenticatorCodeLength,
                isInvalid: store.errorMessage != nil,
                accessibilityLabel: L10n.TwoFactor.codeAccessibilityLabel,
                accessibilityIdentifier: AccessibilityIdentifiers.Settings.twoFactorCodeField,
                alignment: .center
            )
            .onAppear { isCodeFocused = true }
        }
    }

    private func recoveryCodes(_ codes: [String]) -> some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: Metrics.codeColumns),
            spacing: .space4
        ) {
            ForEach(codes, id: \.self) { code in
                Text(code)
                    .type(.body2(.regular))
                    .monospaced()
                    .textSelection(.enabled)
            }
        }
        .padding(.space12)
        .background(
            RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
                .fill(Color.backgroundPrimary)
        )
    }

    private func passwordField(_: TwoFactorFeature.PasswordPrompt) -> some View {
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
