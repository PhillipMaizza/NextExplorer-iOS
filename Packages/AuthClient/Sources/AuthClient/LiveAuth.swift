import CoreModels
import Foundation
import Keychain
import NetworkClient

struct LiveAuth: Sendable {
    let localAuthService: LocalAuthService
    let cookieStore: SessionCookieStore
    let pendingLogouts: PendingLogouts

    func useSession(_ credentials: SessionCredentials) {
        if let cookie = credentials.httpCookie {
            cookieStore.cookieStorage.setCookie(cookie)
        }
    }

    @TaskLocal static var isAddingAccount = false

    private let cookieQueue = DispatchQueue(label: "\(AppIdentity.bundleIdentifier).session-cookies", qos: .default)

    private func onCookieQueue<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
        await withCheckedContinuation { continuation in
            cookieQueue.async(qos: .default, flags: .enforceQoS) {
                continuation.resume(returning: work())
            }
        }
    }

    private func onCookieQueue<T: Sendable>(_ work: @escaping @Sendable () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            cookieQueue.async(qos: .default, flags: .enforceQoS) {
                continuation.resume(with: Result { try work() })
            }
        }
    }

    private func keychainErrors<T>(_ work: () throws -> T) throws -> T {
        do {
            return try work()
        } catch let error as AuthClientError {
            throw error
        } catch {
            throw AuthClientError.keychain(String(describing: error))
        }
    }

    private func signIn(
        _ signedIn: LocalAuthService.SignedIn,
        serverURL: URL,
        authMode: AuthMode = .local
    ) async throws -> User {
        let username = signedIn.user.username
        let userID = signedIn.user.id
        let email = signedIn.user.email
        let displayName = signedIn.user.displayName
        let sessionCookies = signedIn.sessionCookies
        try Task.checkCancellation()
        let isAddition = Self.isAddingAccount
        let stored = try await onCookieQueue {
            let cookieStore = isAddition ? cookieStore.apart : cookieStore
            cookieStore.adopt(sessionCookies, serverURL: serverURL)
            guard let credentials = cookieStore.capture(
                serverURL: serverURL,
                authMode: authMode,
                cookieName: AuthClientConfiguration.CookieName.local,
                username: username,
                userID: userID,
                email: email,
                displayName: displayName
            ) else {
                throw AuthClientError.sessionCookieMissing
            }
            do {
                return try keychainErrors { try self.cookieStore.persist(credentials, isAddition: isAddition) }
            } catch {
                cookieStore.discardUnstoredSession(serverURL: serverURL)
                throw error
            }
        }
        return signedIn.user.named(stored.username)
    }

    func login(_ serverURL: URL, _ identifier: String, _ password: String) async throws -> User {
        let signedIn = try await localAuthService.login(
            serverURL: serverURL,
            identifier: identifier,
            password: password
        )
        return try await signIn(signedIn, serverURL: serverURL)
    }

    func loginTOTP(_ serverURL: URL, _ code: String) async throws -> User {
        let signedIn = try await localAuthService.loginTOTP(serverURL: serverURL, code: code)
        return try await signIn(signedIn, serverURL: serverURL)
    }

    func loginOIDC(_ serverURL: URL, _ browserSession: OIDCBrowserSession) async throws -> User {
        let pkce = try PKCE.generate()
        var components = URLComponents(
            url: serverURL.appendingPathComponent(AuthPath.oidcMobileLogin),
            resolvingAgainstBaseURL: false
        )
        components?.queryItems = [
            URLQueryItem(name: OIDCCallback.QueryKey.codeChallenge, value: pkce.challenge),
            URLQueryItem(name: OIDCCallback.QueryKey.codeChallengeMethod, value: OIDCCallback.challengeMethod),
        ]
        guard let authURL = components?.url else {
            throw AuthClientError.oidcFailed("could not build authorization URL")
        }

        let authenticator = await OIDCWebAuthenticator()
        let callbackURL = try await authenticator.authenticate(
            url: authURL,
            callbackURLScheme: AuthClientConfiguration.oidcCallbackScheme,
            browserSession: browserSession
        )

        let code = try OIDCCallback.code(from: callbackURL)

        let signedIn = try await localAuthService.exchangeOIDC(
            serverURL: serverURL,
            code: code,
            codeVerifier: pkce.verifier
        )
        return try await signIn(signedIn, serverURL: serverURL, authMode: .oidc)
    }

    func restoreSession() async -> SessionCredentials? {
        await onCookieQueue {
            guard let credentials = cookieStore.activeCredentials() else { return nil }
            cookieStore.install(credentials)
            return credentials
        }
    }

    func loadSession() async throws -> SessionCredentials? {
        try await onCookieQueue {
            let stored = try keychainErrors { try cookieStore.loadStoredOrThrow() }
            guard let credentials = stored.active else { return nil }
            cookieStore.install(credentials)
            return credentials
        }
    }

    func listSessions() async -> [SessionCredentials] {
        await onCookieQueue { cookieStore.allSessions() }
    }

    func listSessionsOrThrow() async throws -> [SessionCredentials] {
        try await onCookieQueue {
            try keychainErrors { try cookieStore.loadStoredOrThrow().sessions }
        }
    }

    func activeAccountID() async -> String? {
        await onCookieQueue { cookieStore.activeCredentials()?.accountID }
    }

    func switchAccount(_ accountID: String) async throws -> SessionCredentials? {
        try await onCookieQueue { try keychainErrors { try cookieStore.setActive(id: accountID) } }
    }

    func removeAccount(_ accountID: String) async throws -> SessionCredentials? {
        let removed = await onCookieQueue {
            cookieStore.allSessions().first(where: { $0.accountID == accountID })
        }
        let next = try await onCookieQueue { try keychainErrors { try cookieStore.remove(id: accountID) } }
        if let removed {
            await endSession(removed)
        }
        return next
    }

    func endSession(_ credentials: SessionCredentials) async {
        await onCookieQueue { pendingLogouts.add(credentials, at: Date()) }
        await logOut([credentials])
    }

    func finishLogouts() async {
        await logOut(onCookieQueue { pendingLogouts.sessions(now: Date()) })
    }

    private func logOut(_ sessions: [SessionCredentials]) async {
        var unreachable: [SessionCredentials] = []
        for credentials in sessions {
            do {
                try await localAuthService.logout(serverURL: credentials.serverBaseURL, credentials: credentials)
            } catch {
                if (error as? AuthClientError)?.mayHaveMissedTheServer == true {
                    unreachable.append(credentials)
                }
            }
        }
        let ended = sessions.filter { !unreachable.contains($0) }
        guard !ended.isEmpty else { return }
        await onCookieQueue { pendingLogouts.remove(ended) }
    }

    func clearActiveSession() async throws -> SessionCredentials? {
        try await onCookieQueue { try keychainErrors { try cookieStore.clearActive() } }
    }

    func clearAllSessions() async {
        await onCookieQueue { cookieStore.clearAll() }
    }

    func lockSessions(
        _ shouldLock: @escaping @Sendable (SessionCredentials) -> Bool
    ) async throws -> [SessionCredentials] {
        try await onCookieQueue { try keychainErrors { try cookieStore.lock(where: shouldLock) } }
    }

    func setRequireSignIn(_ accountID: String, _ requireSignIn: RequireSignIn?) async throws {
        try await onCookieQueue {
            try keychainErrors { try cookieStore.setRequireSignIn(requireSignIn, id: accountID) }
        }
    }

    func setProfile(_ accountID: String, _ user: User) async throws {
        try await onCookieQueue {
            try keychainErrors { try cookieStore.setProfile(of: user, id: accountID) }
        }
    }
}
