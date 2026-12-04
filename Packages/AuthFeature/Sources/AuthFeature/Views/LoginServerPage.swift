import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Constants {
    static let buttonHiddenScale: CGFloat = 0.9
    #if os(macOS)
        static let spacing: CGFloat = .space24
        static let horizontalPadding: CGFloat = .space24
    #else
        static let spacing: CGFloat = .space24
        static let horizontalPadding: CGFloat = .space24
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
    @State private var presented: Presented?
    /// Only floors the centered content's `minHeight`.
    @State private var serverScrollHeight: CGFloat = 0

    private enum Presented {
        case serverInfo
        case schemeMenu
    }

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
                .background { LoginPageSurface() }
            }
        }
        .animation(DSMotion.stateFade, value: store.host.isEmpty)
        .onAppear { LocalNetworkPrimer.prime() }
    }

    private func dialog(onCancel: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: FormSheetMetrics.spacing) {
            DialogHeading(title: L10n.Settings.addAccount, message: L10n.Login.serverSubtitle)
            addressField
            if store.scheme == .http {
                DSNote(L10n.Login.plaintextWarning, kind: .warning)
                    .transition(.opacity)
            }
            message
            certificate
            if canAddCertificate {
                Button {
                    isHostFocused = false
                    store.send(.changeClientCertificateTapped)
                } label: {
                    Label { Text(L10n.Login.addClientCertificate) } icon: { IconKit.lock }
                }
                .buttonStyle(.macDS(.tertiary, size: .small))
                .transition(.opacity)
            }
            DialogButtons(
                confirmTitle: L10n.Login.continueButton,
                isConfirmEnabled: !store.host.isEmpty,
                isWorking: store.connectionPhase == .testing,
                confirmIdentifier: AccessibilityIdentifiers.Login.testConnectionButton,
                onCancel: onCancel,
                onConfirm: submitTestConnection
            ) {
                Button {
                    presented = .serverInfo
                } label: {
                    Label { Text(L10n.Login.serverInfoTitle) } icon: { IconKit.help }
                }
                .buttonStyle(.macDS(.tertiary, size: FormSheetMetrics.buttonSize))
                .accessibilityHint(L10n.Login.serverInfoAccessibility)
            }
        }
        .animation(DSMotion.stateFade, value: canAddCertificate)
        .animation(DSMotion.stateFade, value: store.scheme)
        .closesSchemeMenuOnTap($presented.isPresenting(.schemeMenu))
        .dsSheet(isPresented: $presented.isPresenting(.serverInfo)) {
            ServerInfoSheet(onClose: { presented = nil })
        }
    }

    private var addressField: some View {
        LoginServerAddressField(
            store: store,
            menuPlacement: presentation.dialogCancel(horizontalSizeClass) == nil ? .belowField : .popover,
            isSchemeMenuOpen: $presented.isPresenting(.schemeMenu),
            isFocused: isHostFocused,
            isInvalid: errorKind == .error && displayedErrorMessage?.isEmpty == false,
            shakeTrigger: shakeTrigger
        ) {
            hostTextField
        }
    }

    private var canAddCertificate: Bool {
        store.certificatePrompt == nil && store.certificateInUse == nil
            && LoginFormFeature.normalizedURL(scheme: store.scheme, host: store.host) != nil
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
        private var phoneContent: some View {
            VStack(alignment: .leading, spacing: .space16) {
                VStack(alignment: .leading, spacing: .space8) {
                    if !presentation.isAddAccount {
                        Text(L10n.Login.serverQuestion)
                            .type(.headline2)
                            .accessibilityAddTraits(.isHeader)
                    }
                    Text(L10n.Login.serverSubtitle)
                        .type(.body2(.regular), style: .secondary)
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, .space8)
                addressField
                if store.scheme == .http {
                    DSNote(L10n.Login.plaintextWarning, kind: .warning)
                        .transition(.opacity)
                }
                message
                certificate
                testConnectionButton
                    .hiddenWhileEmpty(store.host.isEmpty && !presentation.isAddAccount, scale: 1)
                    .disabled(store.host.isEmpty)
                if canAddCertificate {
                    DSLinkRow(
                        L10n.Login.addClientCertificate,
                        subtitle: L10n.Login.addClientCertificateHint,
                        icon: IconKit.shield,
                        style: .outlined
                    ) {
                        isHostFocused = false
                        store.send(.changeClientCertificateTapped)
                    }
                    .padding(.top, .space8)
                    .transition(.opacity)
                }
                Spacer(minLength: .space24)
                serverInfoButton
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, Constants.horizontalPadding)
            .padding(.top, .space24)
            .padding(.bottom, .space16)
            .animation(DSMotion.stateFade, value: canAddCertificate)
            .animation(DSMotion.stateFade, value: store.scheme)
            .closesSchemeMenuOnTap($presented.isPresenting(.schemeMenu))
        }

        private var serverInfoButton: some View {
            Button {
                presented = .serverInfo
            } label: {
                Label {
                    Text(L10n.Login.serverInfoTitle).type(.body2(.semibold))
                } icon: {
                    IconKit.help
                }
                .foregroundStyle(Color.secondaryText)
                .padding(.horizontal, .space16)
                .frame(minHeight: .size44)
                .dsGlass(isInteractive: true, in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(DSPressableButtonStyle())
            .accessibilityHint(L10n.Login.serverInfoAccessibility)
            .dsSheet(isPresented: $presented.isPresenting(.serverInfo)) {
                ServerInfoSheet(onClose: { presented = nil })
            }
        }
    #endif

    private var content: some View {
        VStack(spacing: Constants.spacing) {
            Spacer(minLength: .space48)
            Text(L10n.Login.serverQuestion)
                .type(titleType)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
            DSSegmentedControl(
                options: LoginFormFeature.URLScheme.allCases,
                selection: Binding(get: { store.scheme }, set: { store.send(.schemeChanged($0)) }),
                shouldAlwaysUsePill: true,
                label: \.displayName
            )
            hostTextField
                .macLargeField(isFocused: isHostFocused)
                .shake(trigger: shakeTrigger)
            message
            certificate
            testConnectionButton
                .hiddenWhileEmpty(store.host.isEmpty, scale: Constants.buttonHiddenScale)
            Spacer(minLength: .space48)
        }
        .padding(.horizontal, Constants.horizontalPadding)
    }

    private var isCompact: Bool {
        #if os(macOS)
            false
        #else
            horizontalSizeClass != .regular
        #endif
    }

    private var titleType: Typography.TextType {
        #if os(macOS)
            .headline1
        #else
            .headline2
        #endif
    }

    private var hostTextField: some View {
        TextField(
            text: Binding(get: { store.host }, set: { store.send(.hostChanged($0)) }),
            prompt: Text(store.scheme.hostPlaceholder).foregroundColor(Color.secondaryText)
        ) {
            EmptyView()
        }
        .type(isCompact ? .body2(.regular) : .body1(.regular))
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
        } else if let warning = missingPortWarning {
            DSNote(warning, kind: .info)
                .transition(.opacity)
        }
    }

    private var errorKind: DSNote.Kind {
        store.certificatePrompt?.kind.noteKind ?? .error
    }

    @ViewBuilder
    private var certificate: some View {
        if let prompt = store.certificatePrompt {
            LoginCertificateButton(kind: prompt.kind) {
                isHostFocused = false
                store.send(.clientCertificateButtonTapped)
            }
            .transition(.opacity)
        } else if let summary = store.certificateInUse {
            LoginCertificateStatus(summary: summary) {
                isHostFocused = false
                store.send(.changeClientCertificateTapped)
            }
            .transition(.opacity)
        }
    }

    private var testConnectionButton: some View {
        let isCollapsed = store.connectionPhase != .idle
        return DSAnimatedButton(
            phase: store.connectionPhase,
            isCollapsed: isCollapsed,
            style: store.connectionPhase.buttonStyle,
            size: .medium,
            isHitEnabled: !isCollapsed,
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

    /// HTTP homelab servers are rarely on port 80, so nudge the user to include one. Shown only
    /// once they have left the field, so it doesn't flash on every keystroke before the port.
    private var missingPortWarning: String? {
        guard store.scheme == .http, !isHostFocused else { return nil }
        let trimmed = store.host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let hostOnly = trimmed.split(separator: "/", maxSplits: 1).first.map(String.init) ?? trimmed
        guard !hostOnly.contains(":") else { return nil }
        return L10n.Login.portHint
    }

    private func submitTestConnection() {
        let wasFocused = isHostFocused
        isHostFocused = false
        LoginKeyboard.send(.testConnectionButtonTapped, to: store, afterDismissing: wasFocused)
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
            host: "nextexplorer.example.com"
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
