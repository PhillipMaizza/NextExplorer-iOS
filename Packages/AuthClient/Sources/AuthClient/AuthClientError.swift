import NetworkClient

public enum AuthClientError: Error, Equatable, Sendable {
    case invalidCredentials
    case sessionExpired
    case sessionCookieMissing
    case network(String)
    case decoding(String)
    case keychain(String)
    case accountNameInUse
    case server(statusCode: Int)
    case noAuthMethodsEnabled
    /// The user dismissed the OIDC web sheet before finishing. A cancellation, not a failure:
    /// the UI clears its in flight state silently rather than showing an error.
    case oidcCancelled
    /// The OIDC bridge flow failed (the web session errored, the callback carried an
    /// `error`, or the exchange could not complete). Carries a short reason for logging.
    case oidcFailed(String)
    /// The password was right and the account asks for a code as well: the login route answered
    /// `{"totpRequired": true}` with no user. The caller asks for the code and calls `loginTOTP`.
    case secondFactorRequired
    /// The code (or recovery code) was refused by `POST /api/auth/login/totp`.
    case invalidCode
    /// The server no longer has a sign in waiting for a code, so the password step starts over.
    case secondFactorExpired
    /// 429 from the login route: covers both the login attempt rate limiter and an
    /// account lockout (the server converts a 423 lockout into a 429 RateLimitError
    /// before it ever reaches the client; confirmed against `backend/src/routes/auth.js`).
    case rateLimited
    /// The server's TLS layer wants a client certificate and none is installed for it.
    case clientCertificateRequired
    /// The installed client certificate was refused by the server.
    case clientCertificateRejected
    case untrustedServerCertificate(PresentedCertificate)
    case serverCertificateChanged
}

extension AuthClientError {
    var mayHaveMissedTheServer: Bool {
        if case let .server(statusCode) = self {
            return statusCode >= HTTPStatus.internalServerError.rawValue
        }
        return isUnreachable
    }
}

public extension AuthClientError {
    var isUnreachable: Bool {
        if case .network = self { true } else { false }
    }

    var isSessionRejection: Bool {
        switch self {
        case .sessionExpired, .sessionCookieMissing, .invalidCredentials,
             .server(statusCode: HTTPStatus.unauthorized.rawValue):
            true
        case .server, .network, .decoding, .keychain, .accountNameInUse, .noAuthMethodsEnabled, .oidcCancelled,
             .oidcFailed,
             .secondFactorRequired, .invalidCode, .secondFactorExpired, .rateLimited,
             .clientCertificateRequired, .clientCertificateRejected, .untrustedServerCertificate,
             .serverCertificateChanged:
            false
        }
    }
}
