import CoreModels
import DependenciesMacros
import Foundation

@DependencyClient
public struct AuthClient: Sendable {
    public var fetchStatus: @Sendable (_ serverURL: URL) async throws -> AuthStatus
    public var fetchBranding: @Sendable (_ serverURL: URL) async throws -> Branding = { _ in Branding() }
    public var login: @Sendable (_ serverURL: URL, _ identifier: String, _ password: String) async throws -> User
    /// The second step of a password sign in, after `login` threw `secondFactorRequired`: sends the
    /// authenticator code (or a recovery code) and persists the session the same way `login` does.
    public var loginTOTP: @Sendable (_ serverURL: URL, _ code: String) async throws -> User
    /// Runs the passkey capable OIDC bridge (ASWebAuthenticationSession + PKCE code exchange)
    /// and, on success, persists the resulting session the same way `login` does. Throws
    /// `AuthClientError.oidcCancelled` when the user dismisses the web sheet.
    public var loginOIDC: @Sendable (_ serverURL: URL, _ browserSession: OIDCBrowserSession) async throws -> User
    public var me: @Sendable (_ serverURL: URL) async throws -> User
    public var logout: @Sendable (_ serverURL: URL) async throws -> Void
    /// Restores the active account's session (installs its cookie), or `nil` if no account is
    /// stored.
    public var restoreSession: @Sendable () async -> SessionCredentials?
    /// Like `restoreSession`, but a keychain that can't be read throws `AuthClientError.keychain`
    /// instead of looking like "no account", so the Share Extension can tell a signed out user
    /// from a session it can't reach. `nil` still means nothing is stored.
    public var loadSession: @Sendable () async throws -> SessionCredentials?
    /// Every signed in account, active first is not guaranteed; callers match `activeAccountID`.
    public var listSessions: @Sendable () async -> [SessionCredentials] = { [] }
    /// Like `listSessions`, but a keychain that can't be read throws `AuthClientError.keychain`
    /// instead of looking like "no accounts". Callers that delete data for every account not in the
    /// list use this one, so an unreadable keychain never reads as "nobody is signed in".
    public var listSessionsOrThrow: @Sendable () async throws -> [SessionCredentials] = { [] }
    public var activeAccountID: @Sendable () async -> String?
    /// Switches the active account and installs its cookie (no reauthentication). Returns the
    /// now active credentials, or `nil` if the id is unknown. A keychain that can't be read throws
    /// `AuthClientError.keychain` and changes nothing.
    public var switchAccount: @Sendable (_ accountID: String) async throws -> SessionCredentials?
    /// Signs one account out: best effort server logout, drops its stored credentials and cookie,
    /// and returns whatever account is active afterwards (`nil` when none remain). A keychain that
    /// can't be read throws `AuthClientError.keychain` and changes nothing, instead of reading as
    /// "no account left".
    public var removeAccount: @Sendable (_ accountID: String) async throws -> SessionCredentials?
    /// Tears down just the active account (session expiry / 401) and returns the next remaining
    /// account, or `nil` when none are left. A keychain that can't be read throws
    /// `AuthClientError.keychain` and changes nothing, instead of reading as "no account left".
    public var clearActiveSession: @Sendable () async throws -> SessionCredentials?
    /// Full teardown: every account signed out (hard reset of the stored set and its cookies).
    public var clearAllSessions: @Sendable () async -> Void
    public var lockSessions: @Sendable (
        _ shouldLock: @escaping @Sendable (SessionCredentials) -> Bool
    ) async throws -> [SessionCredentials]
    public var endSession: @Sendable (_ credentials: SessionCredentials) async -> Void
    public var finishLogouts: @Sendable () async -> Void
    public var setRequireSignIn: @Sendable (_ accountID: String, _ requireSignIn: RequireSignIn?) async throws -> Void
    public var setProfile: @Sendable (_ accountID: String, _ user: User) async throws -> Void
    public var fetchLogo: @Sendable (_ logoURL: URL) async throws -> Data
    public var useSession: @Sendable (_ credentials: SessionCredentials) -> Void
}

public extension AuthClient {
    var addingAccount: AuthClient {
        var client = self
        client.login = { [login] serverURL, identifier, password in
            try await LiveAuth.$isAddingAccount.withValue(true) { try await login(serverURL, identifier, password) }
        }
        client.loginTOTP = { [loginTOTP] serverURL, code in
            try await LiveAuth.$isAddingAccount.withValue(true) { try await loginTOTP(serverURL, code) }
        }
        client.loginOIDC = { [loginOIDC] serverURL, browserSession in
            try await LiveAuth.$isAddingAccount.withValue(true) { try await loginOIDC(serverURL, browserSession) }
        }
        return client
    }
}

public enum OIDCBrowserSession: Sendable {
    case shared
    case ephemeral
}
