import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import NetworkClient
import SwiftUI
import UniformTypeIdentifiers

private enum Metrics {
    static let contentSpacing: CGFloat = .space24
    static let horizontalPadding: CGFloat = .space24
    static let topPadding: CGFloat = .space24
    static let bottomPadding: CGFloat = .space24
    static let footerSpacing: CGFloat = .space12
    static let formID = "form"
}

/// Installs, replaces or removes the client certificate for one server. A native form sheet on
/// the Mac and iPad, a sheet as tall as its content on iPhone.
public struct ClientCertificateSheet: View {
    @Bindable var store: StoreOf<ClientCertificateFeature>
    @FocusState private var isPasswordFocused: Bool
    #if os(iOS)
        @Environment(\.isRegularLayout) private var isRegularLayout
    #endif

    public init(store: StoreOf<ClientCertificateFeature>) {
        self.store = store
    }

    public var body: some View {
        content
            .interactiveDismissDisabled(store.isImporting)
            .onAppear { store.send(.onAppear) }
            .fileImporter(
                isPresented: Binding(
                    get: { store.presentation == .fileImporter },
                    set: { store.send(.fileImporterPresentationChanged($0)) }
                ),
                allowedContentTypes: [.pkcs12]
            ) { result in
                if case let .success(url) = result {
                    store.send(.filePicked(url))
                }
            }
            .dsAlert(isShown: store.presentation == .removalConfirmation) {
                DSAlertSheet(
                    icon: .delete,
                    title: L10n.ClientCertificate.removeTitle,
                    message: L10n.ClientCertificate.removeMessage(store.serverName),
                    confirmTitle: L10n.ClientCertificate.removeConfirm,
                    dismissTitle: L10n.Dialog.keepCertificate,
                    role: .destructive,
                    onConfirm: { store.send(.removeConfirmed) },
                    onDismiss: { store.send(.removeCancelled) }
                )
            }
    }

    @ViewBuilder
    private var content: some View {
        #if os(macOS)
            ClientCertificateMacForm(store: store)
        #else
            if isRegularLayout {
                ClientCertificateMacForm(store: store)
            } else {
                phoneBody
            }
        #endif
    }

    private var phoneBody: some View {
        DSDynamicHeightSheet(maxHeightFraction: DSSheetHeight.tallFraction, dragIndicator: .hidden) {
            ScrollViewReader { proxy in
                phoneForm
                    .id(Metrics.formID)
                    .onChange(of: store.failure) { showPasswordField(proxy) }
                    .onChange(of: store.pendingFile?.name) { showPasswordField(proxy) }
                #if os(iOS)
                    .onReceive(
                        NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)
                    ) { _ in
                        scrollToEnd(proxy)
                    }
                #endif
            }
        } header: {
            DSSheetHeader(
                icon: IconKit.certificate,
                title: L10n.ClientCertificate.title,
                message: store.serverName,
                closeAccessibilityLabel: L10n.Common.close
            ) {
                store.send(.closeButtonTapped)
            }
            .padding(.horizontal, Metrics.horizontalPadding)
            .padding(.top, Metrics.topPadding)
        } footer: {
            DSSheetFooter {
                VStack(spacing: Metrics.footerSpacing) {
                    footerButtons
                }
            }
        }
        .dsDiscardGuard(isDirty: store.isDirty && !store.isImporting, canSave: store.canInstall) {
            store.send(.installButtonTapped)
        }
    }

    private func showPasswordField(_ proxy: ScrollViewProxy) {
        guard store.pendingFile != nil else { return }
        isPasswordFocused = store.failure == nil || store.failure == .wrongPassword
        scrollToEnd(proxy)
    }

    private func scrollToEnd(_ proxy: ScrollViewProxy) {
        withAnimation(DSMotion.stateFade) { proxy.scrollTo(Metrics.formID, anchor: .bottom) }
    }

    private var phoneForm: some View {
        VStack(alignment: .leading, spacing: Metrics.contentSpacing) {
            Text(store.introText)
                .type(.body2(.regular), style: .secondary)
                .fixedSize(horizontal: false, vertical: true)

            if let failure = store.failure, failure != .wrongPassword {
                DSNote(failure.message, kind: .error)
            }

            if let summary = store.installedSummary {
                DSFieldSection(L10n.ClientCertificate.certificateLabel) {
                    VStack(alignment: .leading, spacing: .space8) {
                        ClientCertificateSummaryLines(summary: summary)
                        ClientCertificateExpiryWarning(summary: summary)
                    }
                    .dsCard()
                }
            }

            if let file = store.pendingFile {
                HStack(spacing: .space12) {
                    EmptyGuideTile(icon: IconKit.document, size: .size32)
                    Text(file.name).type(.body2(.semibold)).lineLimit(1).truncationMode(.middle)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .dsCard()
                .accessibilityElement(children: .combine)
                if !store.isFileDead {
                    DSFieldSection(L10n.ClientCertificate.passwordLabel) {
                        DSSecureField(
                            L10n.ClientCertificate.passwordLabel,
                            text: $store.passphrase.sending(\.passphraseChanged),
                            error: store.failure == .wrongPassword ? store.failure?.message : nil
                        )
                        .focused($isPasswordFocused)
                        .submitLabel(.go)
                        .onSubmit { store.send(.installButtonTapped) }
                    }
                }
            }
        }
        .padding(.horizontal, Metrics.horizontalPadding)
        .padding(.top, Metrics.topPadding)
        .padding(.bottom, Metrics.bottomPadding)
    }

    @ViewBuilder
    private var footerButtons: some View {
        if store.isFileDead, store.pendingFile != nil || store.installedSummary == nil {
            Button(L10n.ClientCertificate.chooseAnother) {
                store.send(.chooseFileButtonTapped)
            }
            .buttonStyle(.ds(.primary, width: .full))
        } else if store.pendingFile != nil {
            Button(store.confirmButton.title) {
                store.send(.installButtonTapped)
            }
            .buttonStyle(.ds(.primary, width: .full, isLoading: store.isImporting))
            .disabled(!store.isConfirmButtonEnabled)
            Button(L10n.ClientCertificate.chooseAnother) {
                store.send(.chooseFileButtonTapped)
            }
            .buttonStyle(.ds(.secondary, width: .full))
            .disabled(store.isImporting)
        } else {
            Button(store.confirmButton.title) {
                store.send(.chooseFileButtonTapped)
            }
            .buttonStyle(.ds(.primary, width: .full, isLoading: store.status == .loading))
            .disabled(!store.isConfirmButtonEnabled)
            if store.installedSummary != nil {
                Button(L10n.ClientCertificate.remove, role: .destructive) {
                    store.send(.removeButtonTapped)
                }
                .buttonStyle(.ds(.secondary, width: .full))
            }
        }
    }
}

extension StoreOf<ClientCertificateFeature> {
    static func preview(_ state: ClientCertificateFeature.State) -> StoreOf<ClientCertificateFeature> {
        Store(initialState: state) {
            ClientCertificateFeature()
        } withDependencies: {
            $0.clientCertificateClient = .inMemory(
                state.installedSummary.map { [state.origin: $0] } ?? [:]
            )
        }
    }
}

extension ClientCertificateOrigin {
    static let preview = ClientCertificateOrigin(host: "files.example.com", port: 8443)
}

#Preview("Empty") {
    Color.clear.sheet(isPresented: .constant(true)) {
        ClientCertificateSheet(store: .preview(.init(origin: .preview, status: .empty)))
    }
}

#Preview("Installed") {
    Color.clear.sheet(isPresented: .constant(true)) {
        ClientCertificateSheet(store: .preview(.init(origin: .preview, status: .installed(.preview))))
    }
}

#Preview("Expired") {
    Color.clear.sheet(isPresented: .constant(true)) {
        ClientCertificateSheet(store: .preview(.init(origin: .preview, status: .installed(.previewExpired))))
    }
}

#Preview("File picked") {
    Color.clear.sheet(isPresented: .constant(true)) {
        ClientCertificateSheet(store: .preview(.init(
            origin: .preview,
            status: .empty,
            pendingFile: .init(name: "phillip-iphone.p12", data: Data())
        )))
    }
}

#Preview("Wrong password") {
    Color.clear.sheet(isPresented: .constant(true)) {
        ClientCertificateSheet(store: .preview(.init(
            origin: .preview,
            status: .empty,
            pendingFile: .init(name: "phillip-iphone.p12", data: Data()),
            passphrase: "hunter2",
            importPhase: .failed(.wrongPassword)
        )))
    }
}

#Preview("Invalid file") {
    Color.clear.sheet(isPresented: .constant(true)) {
        ClientCertificateSheet(store: .preview(.init(
            origin: .preview,
            status: .empty,
            importPhase: .failed(.invalidFile)
        )))
    }
}
