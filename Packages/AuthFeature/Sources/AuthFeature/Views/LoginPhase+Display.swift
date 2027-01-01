import DesignSystem
import Localization

extension LoginFormFeature.SubmitPhase {
    var buttonStyle: DSButtonStyle {
        switch self {
        case .idle, .submitting: .primary
        case .success, .codeRequired: .success
        case .failure: .failure
        }
    }
}

extension LoginFormFeature.ConnectionPhase {
    var buttonStyle: DSButtonStyle {
        switch self {
        case .idle, .testing: .primary
        case .success: .success
        case .failure: .failure
        }
    }
}

extension LoginFormFeature.OIDCPhase {
    func buttonStyle(isSSOOnly: Bool) -> DSButtonStyle {
        switch self {
        case .success: .success
        case .idle, .authenticating: isSSOOnly ? .primary : .secondary
        }
    }
}

extension LoginFormFeature.CertificatePrompt.Kind {
    var title: String {
        switch self {
        case .missing: L10n.Login.addClientCertificate
        case .rejected: L10n.Login.manageClientCertificate
        }
    }

    var noteKind: DSNote.Kind {
        switch self {
        case .missing: .info
        case .rejected: .error
        }
    }
}

extension LoginFormFeature.CodeMode {
    var title: String {
        switch self {
        case .authenticator: L10n.Login.codeTitle
        case .recovery: L10n.Login.recoveryTitle
        }
    }

    var intro: String {
        switch self {
        case .authenticator: L10n.Login.codeIntroAuthenticator
        case .recovery: L10n.Login.codeIntroRecovery
        }
    }

    var switchTitle: String {
        switch self {
        case .authenticator: L10n.Login.codeUseRecovery
        case .recovery: L10n.Login.codeUseAuthenticator
        }
    }
}

extension LoginFormFeature.URLScheme {
    func hostPlaceholder(isShort: Bool) -> String {
        switch self {
        case .https: isShort ? "example.com" : "nextexplorer.example.com"
        case .http: "192.168.1.50:3000"
        }
    }
}
