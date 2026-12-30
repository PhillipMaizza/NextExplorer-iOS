import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import NXTSwiftUI
import SampleData
import SwiftUI

private enum Constants {
    static let buttonHiddenScale: CGFloat = 0.9
    static let spacing: CGFloat = .space24
    static let horizontalPadding: CGFloat = .space24
    #if os(macOS)
        static var titleType: Typography.TextType { .headline1 }
    #else
        static var titleType: Typography.TextType { .headline2 }
    #endif
}

/// The sign in form's first page: the server's address, its scheme, a client certificate when
/// the server asks for one, and Test connection.
struct LoginServerPage: View {
    @Bindable var store: StoreOf<LoginFormFeature>
    /// `false` while the launch splash still covers the screen: focusing the host field then
    /// would slide the keyboard up over the splash.
    let shouldAutoFocus: Bool
    let horizontalSizeClass: UserInterfaceSizeClass?
    let shakeTrigger: CGFloat
    let displayedErrorMessage: String?
    var presentation = LoginPresentation.firstLaunch

    @FocusState private var isHostFocused: Bool
    @Environment(\.screen) private var screen
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Only floors the centered content's `minHeight`.
    @State private var serverScrollHeight: CGFloat = 0

    var body: some View {
        Group {
            if let onCancel = presentation.dialogCancel(horizontalSizeClass) {
                dialog(onCancel: onCancel)
            } else {
                ScrollView {
                    page
                        .frame(minHeight: serverScrollHeight)
                        .frame(maxWidth: .infinity)
                }
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { serverScrollHeight = $0 }
                .scrollDismissesKeyboard(.immediately)
                .background(Color.regularCard)
            }
        }
        .animation(DSMotion.stateFade, value: store.host.isEmpty)
        .onAppear { store.send(.serverPageAppeared) }
    }

    private func dialog(onCancel: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: FormSheetMetrics.spacing) {
            DialogHeading(title: L10n.Settings.addAccount, message: L10n.Login.serverSubtitle)
            notice
            #if os(iOS)
                addressField { store.send(.serverInfoButtonTapped) }
            #else
                schemeAndHost
            #endif
            if store.scheme == .http {
                DSNote(L10n.Login.plaintextWarning, kind: .warning)
                    .transition(.opacity)
            }
            message
            certificate
            inlineCertificate
            DialogButtons(
                confirmTitle: L10n.Login.testConnection,
                isConfirmEnabled: !store.host.isEmpty,
                isWorking: store.connectionPhase == .testing,
                confirmIdentifier: AccessibilityIdentifiers.Login.testConnectionButton,
                onCancel: onCancel,
                onConfirm: submitTestConnection
            ) {
                #if os(macOS)
                    LoginServerInfoLink { store.send(.serverInfoButtonTapped) }
                #endif
            }
        }
        .animation(DSMotion.stateFade, value: store.canAddCertificate)
        .animation(DSMotion.stateFade, value: store.scheme)
    }

    @ViewBuilder
    private var inlineCertificate: some View {
        if store.canAddCertificate {
            DSLinkRow(
                L10n.Login.addClientCertificate,
                subtitle: L10n.Login.addClientCertificateHint,
                icon: IconKit.certificate,
                style: .outlined
            ) {
                isHostFocused = false
                store.send(.changeClientCertificateButtonTapped)
            }
            .padding(.top, .space8)
            .transition(.opacity)
        }
    }

    @ViewBuilder
    private var page: some View {
        #if os(iOS)
            if isCompact {
                phoneContent
            } else {
                content
            }
        #else
            content
        #endif
    }

    #if os(iOS)
        private var isSchemeMenuOpen: Binding<Bool> {
            $store.presented.isPresenting(.schemeMenu)
        }

        private func addressField(showInfo: @escaping () -> Void) -> some View {
            LoginServerAddressField(
                scheme: $store.scheme,
                showInfo: showInfo,
                isSchemeMenuOpen: isSchemeMenuOpen,
                isFocused: isHostFocused,
                isInvalid: store.invalidFieldHighlight.isAddressInvalid,
                shakeTrigger: shakeTrigger
            ) {
                hostTextField()
            }
        }

        private var phoneContent: some View {
            VStack(alignment: .leading, spacing: .zero) {
                form
                Spacer(minLength: .space24)
            }
            .padding(.horizontal, Constants.horizontalPadding)
            .padding(.top, .space24)
            .padding(.bottom, .space16)
            .closesSchemeMenuOnTap(isSchemeMenuOpen)
        }

        private var form: some View {
            VStack(alignment: .leading, spacing: .space16) {
                notice
                addressField { store.send(.serverInfoButtonTapped) }
                if store.scheme == .http {
                    DSNote(L10n.Login.plaintextWarning, kind: .warning)
                        .transition(.opacity)
                }
                message
                if let prompt = store.certificate.prompt {
                    Button(prompt.kind.title) {
                        isHostFocused = false
                        store.send(.certificate(.buttonTapped))
                    }
                    .buttonStyle(.ds(.primary, width: .full))
                } else {
                    testConnectionButton
                        .disabled(store.host.isEmpty)
                }
                if store.certificate.prompt == nil,
                   store.connectionPhase == .idle || store.connectionPhase == .failure
                {
                    phoneCertificateRow
                }
            }
            .animation(DSMotion.stateFade, value: store.canAddCertificate)
            .animation(DSMotion.stateFade, value: store.connectionPhase)
            .animation(DSMotion.stateFade, value: store.scheme)
        }

        @ViewBuilder
        private var phoneCertificateRow: some View {
            if let summary = store.certificate.inUse {
                certificateStatus(summary)
            } else {
                inlineCertificate
            }
        }
    #endif

    private var content: some View {
        VStack(spacing: Constants.spacing) {
            Spacer(minLength: .space48)
            Text(L10n.Login.serverQuestion)
                .type(Constants.titleType)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
            #if os(iOS)
                Text(L10n.Login.serverSubtitle)
                    .type(.body2(.regular), style: .secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                form
            #else
                notice
                schemeAndHost
                message
                certificate
                testConnectionButton
                    .hiddenWhileEmpty(store.host.isEmpty, scale: Constants.buttonHiddenScale)
                inlineCertificate
            #endif
            Spacer(minLength: .space48)
        }
        .padding(.horizontal, Constants.horizontalPadding)
        .animation(DSMotion.stateFade, value: store.canAddCertificate)
    }

    @ViewBuilder
    private var schemeAndHost: some View {
        DSSegmentedControl(
            L10n.Login.serverQuestion,
            options: LoginFormFeature.URLScheme.allCases,
            selection: $store.scheme,
            isFullWidth: true,
            label: \.displayName
        )
        hostTextField()
            .regularLargeField(
                isFocused: isHostFocused,
                isInvalid: store.invalidFieldHighlight.isAddressInvalid
            )
            .shake(trigger: shakeTrigger)
    }

    private var isCompact: Bool {
        #if os(macOS)
            false
        #else
            !screen.usesPadDesign
        #endif
    }

    private func hostTextField() -> some View {
        TextField(
            text: $store.host,
            prompt: Text(store.scheme.hostPlaceholder(isShort: dynamicTypeSize.isAccessibilitySize))
                .foregroundStyle(Color.tertiaryText)
        ) {
            EmptyView()
        }
        #if os(iOS)
        .type(.body2(.regular))
        #else
        .type(.body1(.regular))
        #endif
        .tint(Color.accent)
        .autocorrectionDisabled()
        .textInputAutocapitalization(.never)
        .keyboardType(.URL)
        .submitLabel(.go)
        .onSubmit(submitTestConnection)
        .accessibilityIdentifier(AccessibilityIdentifiers.Login.hostField)
        .focused($isHostFocused)
        .onAppear {
            if shouldAutoFocus {
                isHostFocused = true
            }
        }
        .onChange(of: shouldAutoFocus) { _, ready in
            if ready {
                isHostFocused = true
            }
        }
    }

    @ViewBuilder
    private var message: some View {
        if let errorMessage = displayedErrorMessage, !errorMessage.isEmpty {
            DSNote(errorMessage, kind: errorKind)
                .transition(.opacity)
        } else if store.showsMissingPortHint {
            DSNote(L10n.Login.portHint, kind: .info)
                .transition(.opacity)
        }
    }

    @ViewBuilder
    private var notice: some View {
        switch store.notice {
        case .sessionEnded: DSNote(L10n.Login.sessionEndedNotice, kind: .warning)
        case nil: EmptyView()
        }
    }

    private var errorKind: DSNote.Kind {
        store.certificate.prompt?.kind.noteKind ?? .error
    }

    @ViewBuilder
    private var certificate: some View {
        if let prompt = store.certificate.prompt {
            LoginCertificateButton(kind: prompt.kind) {
                isHostFocused = false
                store.send(.certificate(.buttonTapped))
            }
            .transition(.opacity)
        } else if let summary = store.certificate.inUse {
            certificateStatus(summary)
        }
    }

    private func certificateStatus(_ summary: ClientCertificateSummary) -> some View {
        LoginCertificateStatus(summary: summary) {
            isHostFocused = false
            store.send(.changeClientCertificateButtonTapped)
        }
        .transition(.opacity)
    }

    private var testConnectionButton: some View {
        let isCollapsed = store.connectionPhase == .success
        return DSAnimatedButton(
            phase: store.connectionPhase,
            isCollapsed: isCollapsed,
            style: store.connectionPhase.buttonStyle,
            size: .medium,
            action: submitTestConnection
        ) {
            testConnectionButtonLabel
        }
        .accessibilityIdentifier(AccessibilityIdentifiers.Login.testConnectionButton)
    }

    private var testConnectionButtonLabel: some View {
        LoginPhaseGlyph(
            glyph: store.connectionPhase.glyph,
            idleTitle: isCompact ? L10n.Login.continueButton : L10n.Login.testConnection,
            successColor: .white
        )
    }

    private func submitTestConnection() {
        let wasFocused = isHostFocused
        isHostFocused = false
        LoginKeyboard.submit(.testConnection, to: store, afterDismissing: wasFocused)
    }
}

#Preview("Empty") {
    LoginServerPage(
        store: Store(initialState: LoginFormFeature.State()) { LoginFormFeature() },
        shouldAutoFocus: false,
        horizontalSizeClass: .compact,
        shakeTrigger: 0,
        displayedErrorMessage: nil
    )
}

#Preview("Address, http") {
    LoginServerPage(
        store: Store(initialState: LoginFormFeature.State(scheme: .http, host: "192.168.1.50")) {
            LoginFormFeature()
        },
        shouldAutoFocus: false,
        horizontalSizeClass: .compact,
        shakeTrigger: 0,
        displayedErrorMessage: nil
    )
}

#Preview("Error") {
    LoginServerPage(
        store: Store(initialState: LoginFormFeature.State(
            connectionPhase: .failure,
            host: SampleServer.host
        )) {
            LoginFormFeature()
        },
        shouldAutoFocus: false,
        horizontalSizeClass: .compact,
        shakeTrigger: 0,
        displayedErrorMessage: L10n.Login.portHint
    )
}

private extension View {
    func hiddenWhileEmpty(_ isEmpty: Bool, scale: CGFloat) -> some View {
        opacity(isEmpty ? 0 : 1)
            .scaleEffect(isEmpty ? scale : 1)
            .allowsHitTesting(!isEmpty)
            .accessibilityHidden(isEmpty)
            .animation(DSMotion.pop, value: isEmpty)
    }
}
