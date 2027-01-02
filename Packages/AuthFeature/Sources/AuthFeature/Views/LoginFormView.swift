import AuthClient
import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import NXTSwiftUI
import SampleData
import SwiftUI

public struct LoginFormView: View {
    @Bindable var store: StoreOf<LoginFormFeature>
    /// `false` while the launch splash still covers the screen: auto focusing the host field
    /// then would slide the keyboard up over the splash.
    private let shouldAutoFocus: Bool
    private let presentation: LoginPresentation
    private let locked: LockedSignIn?
    /// Submit button's rect in this view's own space: the seed for the sign in circle that
    /// floods the screen with accent, scaling the button itself.
    @State private var submitButtonRect: CGRect = .zero
    @State private var ssoButtonRect: CGRect = .zero
    /// When Reduce Motion is on, the full screen accent flood (a large scaling animation) is
    /// suppressed; `AppView` already hands sign in an instant, motion free reveal instead.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var shakeTrigger: CGFloat = 0
    @State private var identifierShakeTrigger: CGFloat = 0
    @State private var passwordShakeTrigger: CGFloat = 0

    public init(
        store: StoreOf<LoginFormFeature>,
        shouldAutoFocus: Bool = true,
        presentation: LoginPresentation = .firstLaunch,
        locked: LockedSignIn? = nil
    ) {
        self.store = store
        self.shouldAutoFocus = shouldAutoFocus
        self.presentation = presentation
        self.locked = locked
    }

    public var body: some View {
        ZStack {
            if let locked {
                lockedPages(locked)
            } else if presentation.dialogCancel(horizontalSizeClass) != nil {
                pages.loginDialogSurface()
            } else {
                #if os(macOS)
                    MacLoginLayout(
                        currentPage: store.currentPage,
                        isDiagnosticsOffered: store.isSignInLogOffered,
                        onStepSelected: { store.send(.stepSelected($0)) },
                        onServerInfoTapped: { store.send(.serverInfoButtonTapped) },
                        onDiagnosticsTapped: { store.send(.diagnosticsButtonTapped) }
                    ) { pages }
                #else
                    LoginTouchLayout(store: store, presentation: presentation) { pages(showing: $0) }
                #endif
            }
        }
        .resolvingScreen()
        .coordinateSpace(.named(locked == nil ? LoginCoordinateSpace.root : LoginCoordinateSpace.lockedForm))
        .overlay {
            if locked == nil, let floodSeed {
                LoginFloodCircle(seed: floodSeed)
            }
        }
        .preference(key: LoginFloodSeedKey.self, value: locked == nil ? nil : floodSeed)
        .modifier(LoginHapticsModifier(errorMessage: store.errorMessage, connectionPhase: store.connectionPhase))
        .dsSheet(item: $store.scope(
            state: \.certificate.destination?.sheet,
            action: \.certificate.destination.sheet
        )) { certificateStore in
            ClientCertificateSheet(store: certificateStore)
                .resolvingScreen()
        }
        .alert($store.scope(
            state: \.certificate.destination?.serverTrust,
            action: \.certificate.destination.serverTrust
        ))
        .dsSheet(isPresented: $store.presented.isPresenting(.serverInfo)) {
            ServerInfoSheet(onClose: { store.presented = nil })
                .resolvingScreen()
        }
        .dsSheet(isPresented: $store.presented.isPresenting(.diagnostics)) {
            LoginDiagnosticsSheet(
                header: store.diagnosticsHeader,
                entries: store.diagnostics.entries,
                onClose: { store.presented = nil }
            )
        }
        .onChange(of: store.errorMessage) { _, newValue in
            guard newValue != nil else { return }
            withAnimation(DSMotion.stateFade) {
                if store.currentPage == .server {
                    shakeTrigger += 1
                } else {
                    if store.invalidFieldsScope != .password {
                        identifierShakeTrigger += 1
                    }
                    if store.invalidFieldsScope != nil {
                        passwordShakeTrigger += 1
                    }
                }
            }
        }
        .animation(DSMotion.contentReveal, value: store.displayedErrorMessage)
        .animation(DSMotion.contentReveal, value: store.invalidFieldHighlight)
    }

    private var floodSeed: CGRect? {
        guard presentation.shouldFloodIntoApp, !reduceMotion else { return nil }
        if store.hasSignedIn, submitButtonRect != .zero {
            return submitButtonRect
        }
        if store.oidcPhase == .success, ssoButtonRect != .zero {
            return ssoButtonRect
        }
        return nil
    }

    @ViewBuilder
    private func lockedPages(_ locked: LockedSignIn) -> some View {
        switch store.currentPage {
        case .server:
            LockSignInConnecting(
                locked: locked,
                connectionPhase: store.connectionPhase,
                errorMessage: store.displayedErrorMessage,
                onRetry: { store.send(.testConnectionButtonTapped) }
            )
        case .credentials:
            LoginCredentialsPage(
                store: store,
                horizontalSizeClass: horizontalSizeClass,
                identifierShakeTrigger: identifierShakeTrigger,
                passwordShakeTrigger: passwordShakeTrigger,
                isIdentifierFieldInvalid: store.invalidFieldHighlight.isIdentifierInvalid,
                isPasswordFieldInvalid: store.invalidFieldHighlight.isPasswordInvalid,
                displayedErrorMessage: store.displayedErrorMessage,
                submitButtonRect: $submitButtonRect,
                ssoButtonRect: $ssoButtonRect,
                locked: locked
            )
        case .secondFactor:
            LoginSecondFactorPage(
                store: store,
                horizontalSizeClass: horizontalSizeClass,
                displayedErrorMessage: store.displayedErrorMessage,
                submitButtonRect: $submitButtonRect,
                locked: locked
            )
        }
    }

    private var pages: some View {
        pages(showing: store.currentPage)
    }

    private func pages(showing page: LoginFormFeature.Page) -> some View {
        ZStack {
            if page == .server {
                LoginServerPage(
                    store: store,
                    shouldAutoFocus: shouldAutoFocus,
                    horizontalSizeClass: horizontalSizeClass,
                    shakeTrigger: shakeTrigger,
                    displayedErrorMessage: store.displayedErrorMessage,
                    presentation: presentation
                )
                .transition(.dsSlide(from: .leading))
            } else if page == .credentials {
                LoginCredentialsPage(
                    store: store,
                    horizontalSizeClass: horizontalSizeClass,
                    identifierShakeTrigger: identifierShakeTrigger,
                    passwordShakeTrigger: passwordShakeTrigger,
                    isIdentifierFieldInvalid: store.invalidFieldHighlight.isIdentifierInvalid,
                    isPasswordFieldInvalid: store.invalidFieldHighlight.isPasswordInvalid,
                    displayedErrorMessage: store.displayedErrorMessage,
                    submitButtonRect: $submitButtonRect,
                    ssoButtonRect: $ssoButtonRect,
                    presentation: presentation
                )
                .transition(.dsSlide(from: .trailing))
            } else {
                LoginSecondFactorPage(
                    store: store,
                    horizontalSizeClass: horizontalSizeClass,
                    displayedErrorMessage: store.displayedErrorMessage,
                    submitButtonRect: $submitButtonRect,
                    presentation: presentation
                )
                .transition(.dsSlide(from: .trailing))
            }
        }
        .animation(
            DSMotion.pageTransition,
            value: page
        )
    }
}

#Preview("Server") {
    LoginFormView(
        store: Store(initialState: LoginFormFeature.State()) {
            LoginFormFeature()
        } withDependencies: {
            $0.authClient = .previewValue
        }
    )
}

#Preview("Credentials") {
    LoginFormView(
        store: Store(
            initialState: LoginFormFeature.State(
                currentPage: .credentials,
                connectionPhase: .success,
                host: SampleServer.host,
                authStatus: AuthStatus(localEnabled: true, oidcEnabled: false)
            )
        ) {
            LoginFormFeature()
        } withDependencies: {
            $0.authClient = .previewValue
        }
    )
}

#Preview("Credentials Local + SSO") {
    LoginFormView(
        store: Store(
            initialState: LoginFormFeature.State(
                currentPage: .credentials,
                connectionPhase: .success,
                host: SampleServer.host,
                authStatus: AuthStatus(localEnabled: true, oidcEnabled: true)
            )
        ) {
            LoginFormFeature()
        } withDependencies: {
            $0.authClient = .previewValue
        }
    )
}

#Preview("Credentials SSO only") {
    LoginFormView(
        store: Store(
            initialState: LoginFormFeature.State(
                currentPage: .credentials,
                connectionPhase: .success,
                host: "sso.example.com",
                authStatus: AuthStatus(localEnabled: false, oidcEnabled: true)
            )
        ) {
            LoginFormFeature()
        } withDependencies: {
            $0.authClient = .previewValue
        }
    )
}

#Preview("Card · Server (regular)") {
    LoginFormView(
        store: Store(initialState: LoginFormFeature.State()) {
            LoginFormFeature()
        } withDependencies: {
            $0.authClient = .previewValue
        }
    )
    .environment(\.horizontalSizeClass, .regular)
}

#Preview("Card · Credentials (regular)") {
    LoginFormView(
        store: Store(
            initialState: LoginFormFeature.State(
                currentPage: .credentials,
                connectionPhase: .success,
                host: SampleServer.host,
                authStatus: AuthStatus(localEnabled: true, oidcEnabled: true)
            )
        ) {
            LoginFormFeature()
        } withDependencies: {
            $0.authClient = .previewValue
        }
    )
    .environment(\.horizontalSizeClass, .regular)
}

#Preview("Add Account dialog · Server") {
    LoginFormView(
        store: Store(initialState: LoginFormFeature.State(host: SampleServer.otherHost)) {
            LoginFormFeature()
        } withDependencies: {
            $0.authClient = .previewValue
        },
        shouldAutoFocus: false,
        presentation: .addAccount(onClose: {})
    )
    .environment(\.horizontalSizeClass, .regular)
}

#Preview("Add Account dialog · Log In") {
    LoginFormView(
        store: Store(
            initialState: LoginFormFeature.State(
                currentPage: .credentials,
                connectionPhase: .success,
                host: SampleServer.otherHost,
                authStatus: AuthStatus(localEnabled: true, oidcEnabled: true)
            )
        ) {
            LoginFormFeature()
        } withDependencies: {
            $0.authClient = .previewValue
        },
        presentation: .addAccount(onClose: {})
    )
    .environment(\.horizontalSizeClass, .regular)
}
