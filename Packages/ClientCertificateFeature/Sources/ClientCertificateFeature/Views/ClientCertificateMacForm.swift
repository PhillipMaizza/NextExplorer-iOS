import ComposableArchitecture
import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    static let factIndent: CGFloat = .space16 + .size24 + .space12
    static let factIconSize: CGFloat = .size24
    #if os(iOS)
        /// Three buttons (Remove, Close, Replace) truncate at the default 480.
        static let width: CGFloat = 600
    #else
        static let width = FormSheetMetrics.width
    #endif
}

struct ClientCertificateMacForm: View {
    @Bindable var store: StoreOf<ClientCertificateFeature>
    @FocusState private var isPasswordFocused: Bool

    private var generalFailure: String? {
        switch store.failure {
        case .removal, .wrongPassword, nil: nil
        case let failure?: failure.message
        }
    }

    var body: some View {
        FormSheet(
            title: L10n.ClientCertificate.title,
            message: store.introText,
            confirmTitle: store.confirmButton.title,
            isConfirmEnabled: store.isConfirmButtonEnabled,
            phase: FormSheetPhase(isWorking: store.isImporting),
            errorMessage: generalFailure,
            cancelTitle: L10n.Common.close,
            isCancelEnabled: !store.isImporting,
            destructiveTitle: store.pendingFile == nil && store.installedSummary != nil
                ? L10n.ClientCertificate.remove
                : nil,
            onDestructive: { store.send(.removeButtonTapped) },
            width: Metrics.width,
            layout: .platformDefault,
            onCancel: { store.send(.closeButtonTapped) },
            onConfirm: confirmAction
        ) {
            VStack(alignment: .leading, spacing: .zero) {
                CertificateFact(label: L10n.ClientCertificate.serverLabel, icon: IconKit.serverRack) {
                    Text(store.serverName)
                        .type(.body1(.semibold))
                        .textSelection(.enabled)
                }
                Divider().padding(.leading, Metrics.factIndent)
                CertificateFact(label: L10n.ClientCertificate.certificateLabel, icon: IconKit.lock) {
                    VStack(alignment: .leading, spacing: .space4) {
                        ClientCertificateSummaryLines(summary: store.installedSummary)
                        ClientCertificateExpiryWarning(summary: store.installedSummary)
                    }
                }
            }
            .regularGroupedRows()
            .padding(.bottom, .space16)
            if let file = store.pendingFile {
                VStack(alignment: .leading, spacing: .space16) {
                    VStack(alignment: .leading, spacing: .zero) {
                        CertificateFact(label: L10n.ClientCertificate.fileLabel, icon: IconKit.document) {
                            HStack(spacing: .space8) {
                                Text(file.name)
                                    .type(.body1(.semibold))
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Spacer(minLength: .zero)
                                Button(L10n.ClientCertificate.chooseAnother) { store.send(.chooseFileButtonTapped) }
                                    .buttonStyle(.ds(.secondary, size: .small))
                                    .disabled(store.isImporting)
                            }
                        }
                    }
                    .regularGroupedRows()
                    if !store.isFileDead {
                        VStack(alignment: .leading, spacing: .space8) {
                            Text(L10n.ClientCertificate.passwordLabel)
                                .type(.body3(.semibold), style: .secondary)
                            DSSecureField(
                                L10n.ClientCertificate.passwordLabel,
                                text: $store.passphrase.sending(\.passphraseChanged),
                                prompt: Text(L10n.ClientCertificate.passwordPrompt),
                                error: store.failure == .wrongPassword ? store.failure?.message : nil
                            )
                            .focused($isPasswordFocused)
                            .onSubmit { store.send(.installButtonTapped) }
                        }
                        .onAppear { isPasswordFocused = true }
                    }
                }
                .regularDialogReveal()
            }
        } below: {
            if store.failure == .removal {
                DSNote(ClientCertificateFeature.Failure.removal.message, kind: .error)
                    .regularDialogReveal()
            }
        }
        .onChange(of: store.failure) { _, failure in
            if failure == .wrongPassword {
                isPasswordFocused = true
            }
        }
    }

    private func confirmAction() {
        store.send(store.confirmButton.action)
    }
}

private struct CertificateFact<Content: View>: View {
    let label: String
    let icon: Image
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(alignment: .top, spacing: .space12) {
            icon
                .resizable()
                .scaledToFit()
                .frame(width: Metrics.factIconSize, height: Metrics.factIconSize)
                .foregroundStyle(Color.primaryDS)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: .space4) {
                Text(label).type(.body3(.semibold), style: .secondary)
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, .space16)
        .padding(.vertical, .space16)
    }
}

#if os(macOS)
    #Preview("Empty") {
        ClientCertificateSheet(store: .preview(.init(origin: .preview, status: .empty)))
    }

    #Preview("Installed") {
        ClientCertificateSheet(store: .preview(.init(origin: .preview, status: .installed(.preview))))
    }

    #Preview("File picked, wrong password") {
        ClientCertificateSheet(store: .preview(.init(
            origin: .preview,
            status: .installed(.previewExpired),
            pendingFile: .init(name: "phillip-mac.p12", data: Data()),
            importPhase: .failed(.wrongPassword)
        )))
    }
#endif
