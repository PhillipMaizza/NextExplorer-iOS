import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import NXTSwiftUI
import SampleData
import SwiftUI

private enum Metrics {
    static let sectionSpacing: CGFloat = .space24
    static let contentSpacing: CGFloat = .space16
    static let horizontalPadding: CGFloat = .space16
    static let codeColumns = 2
    static let lowRecoveryCodes = 2
    static let codeSpacing: CGFloat = .space24
    static let codeStepID = "codeStep"
}

/// Turn two factor authentication on or off for the signed in account, mirroring the web
/// client's two factor settings.
public struct TwoFactorView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var store: StoreOf<TwoFactorFeature>

    public init(store: StoreOf<TwoFactorFeature>) {
        self.store = store
    }

    @FocusState private var isCodeFocused: Bool

    public var body: some View {
        ScrollViewReader { proxy in
            page
                .onChange(of: isCodeFocused) { showCodeStep(proxy) }
                .onChange(of: store.errorMessage) { showCodeStep(proxy) }
        }
    }

    private func showCodeStep(_ proxy: ScrollViewProxy) {
        guard isCodeFocused else { return }
        withAnimation(DSMotion.stateFade) { proxy.scrollTo(Metrics.codeStepID, anchor: .top) }
    }

    private var isCentred: Bool {
        switch store.phase {
        case .loading, .failed, .off: true
        case .on, .enrolling, .showingRecoveryCodes: false
        }
    }

    private var page: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.sectionSpacing) {
                switch store.phase {
                case .loading:
                    offSection.skeletonRow()
                case let .failed(message):
                    EmptyGuide(title: L10n.Common.loadFailedTitle, isEmbedded: true) {
                        EmptyGuideTile(icon: IconKit.error, tone: .negative)
                    } detail: {
                        GuideBody(message)
                    } actions: {
                        GuideButton(L10n.Common.retry) { store.send(.retryButtonTapped) }
                    }
                case .off:
                    offSection
                case let .on(recoveryCodesLeft):
                    onSection(recoveryCodesLeft: recoveryCodesLeft)
                case let .enrolling(setup):
                    enrollingSection(setup)
                case let .showingRecoveryCodes(codes):
                    recoveryCodesSection(codes)
                }
            }
            .padding(.horizontal, Metrics.horizontalPadding)
            .padding(.vertical, Metrics.contentSpacing)
        }
        .guideAlignment(isGuideShown: isCentred)
        .backgroundGradient(bottomEdge: .faded)
        .navigationTitle(L10n.TwoFactor.navigationTitle)
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .navigationBarBackButtonHidden(store.isShowingRecoveryCodes || store.isWorking)
        .toolbar {
            if store.isShowingRecoveryCodes {
                ToolbarItem(placement: .topBarLeading) {
                    Button { store.send(.leaveCodesButtonTapped) } label: {
                        IconKit.back.foregroundStyle(Color.primaryDS)
                    }
                    .accessibilityLabel(L10n.Common.back)
                }
            }
        }
        .dsAlert(isPresented: .shown(store.leavingCodes == .asking)) {
            DSAlertSheet(
                icon: .warning,
                title: L10n.TwoFactor.leaveCodesTitle,
                message: L10n.TwoFactor.leaveCodesMessage,
                confirmTitle: L10n.TwoFactor.leaveCodesConfirm,
                dismissTitle: L10n.Dialog.stayHere,
                role: .destructive,
                onConfirm: {
                    store.send(.recoveryCodesDoneButtonTapped)
                    dismiss()
                },
                onDismiss: { store.send(.leaveCodesCancelled) }
            )
        }
        .task { store.send(.task) }
    }

    // MARK: - Phases

    private var offSection: some View {
        VStack(alignment: .leading, spacing: Metrics.contentSpacing) {
            EmptyGuide(title: L10n.TwoFactor.addStepTitle, isEmbedded: true) {
                EmptyGuideTile(icon: IconKit.twoFactor)
            } detail: {
                GuideBody(L10n.TwoFactor.offIntro)
            } actions: {
                GuideButton(L10n.TwoFactor.turnOnButton) { store.send(.turnOnButtonTapped) }
                    .disabled(store.isWorking)
            }
            errorCard
        }
    }

    private func onSection(recoveryCodesLeft: Int) -> some View {
        VStack(alignment: .leading, spacing: Metrics.contentSpacing) {
            let isLow = recoveryCodesLeft <= Metrics.lowRecoveryCodes
            if isLow {
                DSNote(L10n.TwoFactor.onTitle, kind: .success)
                DSNote(
                    L10n.TwoFactor.lowCodesHint,
                    kind: .warning,
                    title: L10n.TwoFactor.lowCodes(recoveryCodesLeft)
                )
            } else {
                DSNote(
                    L10n.TwoFactor.recoveryCodesLeft(recoveryCodesLeft),
                    kind: .success,
                    title: L10n.TwoFactor.onTitle
                )
            }
            if let prompt = store.passwordPrompt {
                passwordPrompt(prompt)
            } else {
                errorCard
                Button(L10n.TwoFactor.newCodesButton) {
                    store.send(.newRecoveryCodesButtonTapped)
                }
                .buttonStyle(.ds(isLow ? .primary : .secondary, width: .full))
                .formActionAlignment()
                Button(L10n.TwoFactor.turnOffButton, role: .destructive) {
                    store.send(.turnOffButtonTapped)
                }
                .buttonStyle(.ds(.secondary, width: .full))
                .formActionAlignment()
            }
        }
    }

    private func enrollingSection(_ setup: TwoFactorSetup) -> some View {
        VStack(alignment: .leading, spacing: Metrics.contentSpacing) {
            Card {
                stepTitle(1, L10n.TwoFactor.stepAddKey)
                if let url = setup.authenticatorURL {
                    Link(L10n.TwoFactor.openAppButton, destination: url)
                        .buttonStyle(.ds(.primary, width: .full))
                }
                LabeledField(L10n.TwoFactor.keyLabel) {
                    CopyField(setup.secret) { PlatformPasteboard.copySecret(setup.secret) }
                }
                Divider()
                qrCode
            }
            Card {
                stepTitle(2, L10n.TwoFactor.stepEnterCode)
                DSCodeBoxes(
                    code: $store.code.sending(\.codeChanged),
                    isFocused: $isCodeFocused,
                    length: CredentialRules.authenticatorCodeLength,
                    isInvalid: store.errorMessage != nil,
                    accessibilityLabel: L10n.TwoFactor.codeAccessibilityLabel,
                    accessibilityIdentifier: AccessibilityIdentifiers.Settings.twoFactorCodeField
                )
                .onSubmit { store.send(.confirmButtonTapped) }
                errorCard
                Button(L10n.TwoFactor.confirmButton) {
                    store.send(.confirmButtonTapped)
                }
                .buttonStyle(.ds(.primary, width: .full, isLoading: store.isWorking))
                .disabled(store.code.count != CredentialRules.authenticatorCodeLength)
            }
            .id(Metrics.codeStepID)
            Button(L10n.Common.cancel) {
                store.send(.cancelSetupButtonTapped)
            }
            .buttonStyle(.ds(.ghost, width: .full))
            .disabled(store.isWorking)
            .formActionAlignment()
        }
    }

    private func stepTitle(_ number: Int, _ title: String) -> some View {
        HStack(spacing: .space8) {
            Text(number, format: .number)
                .type(.body3(.semibold), style: .custom(.accentText))
                .frame(width: .size24, height: .size24)
                .background(Circle().fill(Color.accent.opacity(.opacityWash)))
            Text(title).type(.body1(.semibold), style: .primaryOnSurface)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private var qrCode: some View {
        let isShown = store.qrCodeDisplay == .shown
        Button {
            store.send(.qrCodeToggled, animation: DSMotion.stateFade)
        } label: {
            HStack {
                Text(isShown ? L10n.TwoFactor.hideQRCode : L10n.TwoFactor.showQRCode)
                    .type(.body2(.semibold), style: .primaryOnSurface)
                Spacer()
                DisclosureChevron(isExpanded: isShown)
            }
            .frame(minHeight: .size44)
            .contentShape(Rectangle())
        }
        .buttonStyle(DSPressableButtonStyle())
        if isShown {
            VStack(spacing: .space8) {
                QRCodeView(png: store.qrCodePNG, accessibilityLabel: L10n.TwoFactor.qrAccessibilityLabel)
                Text(L10n.TwoFactor.qrHint).type(.body3(.regular), style: .secondary)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func recoveryCodesSection(_ codes: [String]) -> some View {
        let text = codes.joined(separator: "\n")
        return VStack(alignment: .leading, spacing: Metrics.contentSpacing) {
            DSNote(L10n.TwoFactor.recoveryIntro, kind: .info, title: L10n.TwoFactor.recoveryTitle)
            Card {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: Metrics.codeColumns),
                    spacing: Metrics.codeSpacing
                ) {
                    ForEach(codes, id: \.self) { code in
                        Text(code)
                            .type(.body2(.regular), style: .primaryOnSurface)
                            .monospaced()
                            .textSelection(.enabled)
                            .leftToRightText()
                    }
                }
            }
            DSButtonPair {
                Button(L10n.TwoFactor.copyCodesButton) {
                    PlatformPasteboard.copySecret(text)
                }
                .buttonStyle(.ds(.secondary, width: .full))
            } other: {
                ShareLink(item: text) { Text(L10n.TwoFactor.shareCodesButton) }
                    .buttonStyle(.ds(.secondary, width: .full))
            }
            Button(L10n.TwoFactor.recoveryDoneButton) {
                store.send(.recoveryCodesDoneButtonTapped)
            }
            .buttonStyle(.ds(.primary, width: .full))
            .formActionAlignment()
        }
    }

    private func passwordPrompt(_ prompt: TwoFactorFeature.PasswordPrompt) -> some View {
        VStack(alignment: .leading, spacing: Metrics.contentSpacing) {
            DSNote(prompt.action.message, kind: prompt.action.noteKind)
            LabeledField(L10n.TwoFactor.passwordField) {
                DSSecureField(
                    L10n.TwoFactor.passwordField,
                    text: $store.promptPassword,
                    error: store.errorMessage
                )
                .textContentType(.password)
                .onSubmit { store.send(.passwordPromptConfirmed) }
            }
            Button(prompt.action.confirmTitle) {
                store.send(.passwordPromptConfirmed)
            }
            .buttonStyle(.ds(prompt.action.confirmStyle, width: .full, isLoading: store.isWorking))
            .disabled(!store.isPasswordPromptConfirmEnabled)
            .formActionAlignment()
            Button(L10n.Common.cancel) {
                store.send(.passwordPromptCancelled)
            }
            .buttonStyle(.ds(.ghost, width: .full))
            .disabled(store.isWorking)
            .formActionAlignment()
        }
    }

    // MARK: - Pieces

    @ViewBuilder
    private var errorCard: some View {
        if let message = store.errorMessage {
            DSNote(message, kind: .error)
        }
    }
}

private enum PreviewFixtures {
    static let serverURL = SampleServer.url
    static let setup = TwoFactorSetup(
        secret: SampleSecret.totp,
        uri: "otpauth://totp/NextExplorer:alice?secret=JBSWY3DPEHPK3PXP&issuer=NextExplorer"
    )
    static let codes = [
        SampleSecret.recoveryCode,
        "K3QWE-7RTYU",
        "ABCDE-FGHJK",
        "MNPQR-STUVW",
        "XY234-56789",
        "ZZ2AA-3BB44",
        "CC5DD-6EE77",
        "FF8GG-9HH22",
    ]

    @MainActor
    static func view(_ state: TwoFactorFeature.State) -> some View {
        NavigationStack {
            TwoFactorView(store: Store(initialState: state) { EmptyReducer() })
        }
    }
}

#Preview("Loading") { PreviewFixtures.view(.init(serverURL: PreviewFixtures.serverURL, phase: .loading)) }
#Preview("Failed") { PreviewFixtures.view(.init(
    serverURL: PreviewFixtures.serverURL,
    phase: .failed(SampleName.serverUnreachable)
)) }
#Preview("Off") { PreviewFixtures.view(.init(serverURL: PreviewFixtures.serverURL, phase: .off)) }
#Preview("On") { PreviewFixtures.view(.init(serverURL: PreviewFixtures.serverURL, phase: .on(recoveryCodesLeft: 8))) }
#Preview("Enrolling") { PreviewFixtures.view(.init(
    serverURL: PreviewFixtures.serverURL,
    phase: .enrolling(PreviewFixtures.setup)
)) }
#Preview("Enrolling, wrong code") {
    PreviewFixtures.view({
        var state = TwoFactorFeature.State(
            serverURL: PreviewFixtures.serverURL,
            phase: .enrolling(PreviewFixtures.setup)
        )
        state.errorMessage = "That code didn't match."
        return state
    }())
}

#Preview("Recovery codes") { PreviewFixtures.view(.init(
    serverURL: PreviewFixtures.serverURL,
    phase: .showingRecoveryCodes(PreviewFixtures.codes)
)) }
#Preview("Turn off, password") {
    PreviewFixtures.view({
        var state = TwoFactorFeature.State(serverURL: PreviewFixtures.serverURL, phase: .on(recoveryCodesLeft: 8))
        state.passwordPrompt = .init(action: .turnOff)
        return state
    }())
}

#Preview("New codes, wrong password") {
    PreviewFixtures.view({
        var state = TwoFactorFeature.State(serverURL: PreviewFixtures.serverURL, phase: .on(recoveryCodesLeft: 2))
        state.passwordPrompt = .init(action: .newRecoveryCodes)
        state.errorMessage = "Password is incorrect."
        return state
    }())
}
