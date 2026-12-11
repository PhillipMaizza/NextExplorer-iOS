import AuthClient
import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import Foundation
import Localization
import NetworkClient

public extension LoginFormFeature {
    enum URLScheme: String, CaseIterable, Equatable, Hashable, Sendable, Identifiable {
        case https
        case http

        public var id: String {
            rawValue
        }

        public var displayName: String {
            rawValue
        }
    }

    enum Page: Equatable, Sendable {
        case server
        case credentials
        case secondFactor
    }

    enum ConnectionPhase: Equatable, Sendable {
        case idle
        case testing
        case success
        case failure
    }

    enum CodeMode: Equatable, Sendable {
        case authenticator
        case recovery
    }

    enum SubmitPhase: Equatable, Sendable {
        case idle
        case submitting
        case success
        case codeRequired
        case failure
    }

    enum OIDCPhase: Equatable, Sendable {
        case idle
        case authenticating
        case success
    }

    struct CertificatePrompt: Equatable, Sendable {
        public enum Kind: Equatable, Sendable, CaseIterable {
            case missing
            case rejected
        }

        public var origin: ClientCertificateOrigin
        public var kind: Kind

        public init(origin: ClientCertificateOrigin, kind: Kind) {
            self.origin = origin
            self.kind = kind
        }
    }

    enum InvalidFieldScope: Equatable, Sendable {
        case identifierAndPassword
        case password
    }

    enum Presented: Equatable, Hashable, Sendable {
        case serverInfo
        case schemeMenu
        case diagnostics
    }

    enum FocusField: Equatable, Hashable, Sendable {
        case identifier
        case password
        case code
    }

    enum InvalidFieldHighlight: Equatable, Sendable {
        case none
        case identifier
        case password
        case identifierAndPassword

        var isIdentifierInvalid: Bool {
            self == .identifier || self == .identifierAndPassword
        }

        var isPasswordInvalid: Bool {
            self == .password || self == .identifierAndPassword
        }

        init(scope: InvalidFieldScope?) {
            switch scope {
            case .identifierAndPassword: self = .identifierAndPassword
            case .password: self = .password
            case nil: self = .identifier
            }
        }
    }

    enum KeyboardSubmission: Equatable, Sendable {
        case testConnection
        case signIn
        case singleSignOn

        var action: Action {
            switch self {
            case .testConnection: .testConnectionButtonTapped
            case .signIn: .continueButtonTapped
            case .singleSignOn: .ssoButtonTapped
            }
        }
    }

    @ObservableState
    struct State: Equatable {
        public var presented: Presented?
        public var focusedField: FocusField?
        public var displayedErrorMessage: String?
        var invalidFieldHighlight = InvalidFieldHighlight.none
        var logoImageData: Data?
        public var currentPage: Page
        public var connectionPhase: ConnectionPhase
        public var scheme: URLScheme
        public var host: String
        var isSchemeSetByUser: Bool = false
        public var identifier: String
        public var password: String
        public var code: String
        public var codeMode: CodeMode
        @ObservationStateIgnored var diagnostics = LoginDiagnostics()

        var serverURL: URL? {
            LoginFormFeature.normalizedURL(scheme: scheme, host: host)
        }

        var diagnosticsHeader: [String] {
            LoginDiagnostics.environmentHeader()
        }

        var canAddCertificate: Bool {
            certificatePrompt == nil && certificateInUse == nil && serverURL != nil
        }

        var canSubmitCredentials: Bool {
            !identifier.trimmed.isEmpty && !password.isEmpty
        }

        var canSubmitCode: Bool {
            !code.trimmed.isEmpty && submitPhase == .idle
        }

        public var showsMissingPortHint: Bool {
            guard scheme == .http else { return false }
            let trimmed = host.trimmed
            guard !trimmed.isEmpty else { return false }
            let hostOnly = trimmed.split(separator: "/", maxSplits: 1).first.map(String.init) ?? trimmed
            return !hostOnly.contains(":")
        }

        public var passwordReveal: PasswordReveal
        public var submitPhase: SubmitPhase
        public var oidcPhase: OIDCPhase
        public var errorMessage: String?
        public var invalidFieldsScope: InvalidFieldScope?
        public var authStatus: AuthStatus?
        public var branding: Branding?
        public var certificatePrompt: CertificatePrompt?
        public var certificateInUse: ClientCertificateSummary?
        @Presents public var clientCertificate: ClientCertificateFeature.State?
        public var browserSession: OIDCBrowserSession = .shared

        public init(
            currentPage: Page = .server,
            connectionPhase: ConnectionPhase = .idle,
            scheme: URLScheme = .https,
            host: String = "",
            identifier: String = "",
            password: String = "",
            code: String = "",
            codeMode: CodeMode = .authenticator,
            passwordReveal: PasswordReveal = .hidden,
            submitPhase: SubmitPhase = .idle,
            oidcPhase: OIDCPhase = .idle,
            errorMessage: String? = nil,
            invalidFieldsScope: InvalidFieldScope? = nil,
            authStatus: AuthStatus? = nil,
            branding: Branding? = nil,
            certificatePrompt: CertificatePrompt? = nil,
            certificateInUse: ClientCertificateSummary? = nil,
            clientCertificate: ClientCertificateFeature.State? = nil
        ) {
            self.currentPage = currentPage
            self.connectionPhase = connectionPhase
            self.scheme = scheme
            self.host = host
            self.identifier = identifier
            self.password = password
            self.code = code
            self.codeMode = codeMode
            self.passwordReveal = passwordReveal
            self.submitPhase = submitPhase
            self.oidcPhase = oidcPhase
            self.errorMessage = errorMessage
            self.invalidFieldsScope = invalidFieldsScope
            self.authStatus = authStatus
            self.branding = branding
            self.certificatePrompt = certificatePrompt
            self.certificateInUse = certificateInUse
            self.clientCertificate = clientCertificate
        }

        public init(knownServer serverURL: URL, identifier: String = "") {
            self.init(
                scheme: serverURL.scheme == URLScheme.http.rawValue ? .http : .https,
                host: serverURL.serverHost,
                identifier: identifier
            )
            browserSession = .ephemeral
        }

        var serverHost: String? {
            LoginFormFeature.normalizedURL(scheme: scheme, host: host)?.host(percentEncoded: false)
        }

        var isSignInLogOffered: Bool {
            submitPhase == .idle
                && oidcPhase == .idle
                && diagnostics.problemCount >= LoginDiagnostics.problemsBeforeOffer
        }

        mutating func logError(_ step: String, _ error: AuthClientError, at timestamp: Date) {
            diagnostics.record(
                "\(step): \(LoginDiagnostics.describe(error, host: serverHost))",
                isProblem: LoginDiagnostics.isProblem(error),
                at: timestamp
            )
        }

        mutating func resetConnection() {
            currentPage = .server
            connectionPhase = .idle
            code = ""
            codeMode = .authenticator
            submitPhase = .idle
            oidcPhase = .idle
            authStatus = nil
            branding = nil
            logoImageData = nil
            clearError()
            certificatePrompt = nil
            if LoginFormFeature.origin(scheme: scheme, host: host) == nil {
                certificateInUse = nil
            }
        }

        mutating func clearSubmitError() {
            guard currentPage == .credentials else { return }
            clearError()
        }

        mutating func clearError() {
            errorMessage = nil
            invalidFieldsScope = nil
        }
    }
}
