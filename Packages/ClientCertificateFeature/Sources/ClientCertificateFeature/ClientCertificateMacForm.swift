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

    var body: some View {
        FormSheet(
            title: L10n.ClientCertificate.title,
            message: L10n.ClientCertificate.intro,
            confirmTitle: confirmTitle,
            isConfirmEnabled: store.pendingFile == nil ? store.status != .loading : store.canInstall,
            phase: FormSheetPhase(isWorking: store.isImporting),
            errorMessage: store.failure == .removal ? nil : store.failure.map(\.message),
            cancelTitle: L10n.Common.close,
            destructiveTitle: store.pendingFile == nil && store.installedSummary != nil
                ? L10n.ClientCertificate.remove
                : nil,
            onDestructive: { store.send(.removeTapped) },
            width: Metrics.width,
            onCancel: { store.send(.closeTapped) },
            onConfirm: confirmAction
        ) {
            VStack(alignment: .leading, spacing: .zero) {
                CertificateFact(label: L10n.ClientCertificate.serverLabel, icon: IconKit.server) {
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
                                Button(L10n.ClientCertificate.chooseAnother) { store.send(.chooseFileTapped) }
                                    .buttonStyle(.regularDS(.primary, size: .small))
                            }
                        }
                    }
                    .regularGroupedRows()
                    VStack(alignment: .leading, spacing: .space8) {
                        Text(L10n.ClientCertificate.passwordLabel)
                            .type(.body3(.semibold), style: .secondary)
                        DSSecureField(
                            L10n.ClientCertificate.passwordLabel,
                            text: $store.passphrase.sending(\.passphraseChanged),
                            prompt: Text(L10n.ClientCertificate.passwordPrompt)
                        )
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
    }

    private var confirmTitle: String {
        if store.pendingFile != nil {
            return L10n.ClientCertificate.install
        }
        return store.installedSummary == nil ? L10n.ClientCertificate.chooseFile : L10n.ClientCertificate.replace
    }

    private func confirmAction() {
        store.send(store.pendingFile == nil ? .chooseFileTapped : .installTapped)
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
