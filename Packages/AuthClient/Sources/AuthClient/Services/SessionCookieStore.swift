import CoreModels
import Foundation
import Keychain
import OSLog

struct SessionCookieStore: Sendable {
    let keychainClient: KeychainClient
    let cookieStorage: HTTPCookieStorage

    private enum Constants {
        static let logSubsystem = "app.nextplorer.authclient"
        static let logCategory = "SessionCookieStore"
    }

    private static let logger = Logger(subsystem: Constants.logSubsystem, category: Constants.logCategory)
    private static let storageKey = "storedSessions"
    /// The single-session key used before multi-server. Migrated into `storageKey` on first read.
    private static let legacyStorageKey = "currentSession"

    var apart: SessionCookieStore {
        SessionCookieStore(
            keychainClient: keychainClient,
            cookieStorage: URLSessionConfiguration.ephemeral.httpCookieStorage ?? cookieStorage
        )
    }

    func capture(
        serverURL: URL,
        authMode: AuthMode,
        cookieName: String,
        username: String?,
        userID: String? = nil,
        email: String? = nil,
        displayName: String? = nil
    ) -> SessionCredentials? {
        guard let host = serverURL.host else { return nil }
        let matching = cookieStorage.cookies(for: serverURL)?.first { $0.name == cookieName }
        guard let cookie = matching else { return nil }

        return SessionCredentials(
            serverBaseURL: serverURL,
            authMode: authMode,
            cookieName: cookie.name,
            cookieValue: cookie.value,
            cookieDomain: cookie.domain.isEmpty ? host : cookie.domain,
            cookiePath: cookie.path.isEmpty ? "/" : cookie.path,
            isCookieSecure: cookie.isSecure,
            expiresAt: cookie.expiresDate,
            username: username,
            userID: userID,
            email: email,
            displayName: displayName
        )
    }

    // MARK: Stored set

    /// Loads the persisted account set, migrating a legacy single-session blob on the way if that
    /// is all that exists. A keychain that can't be read looks like no accounts here; use
    /// `loadStoredOrThrow` where the difference matters.
    func loadStored() -> StoredSessions {
        (try? loadStoredOrThrow()) ?? StoredSessions()
    }

    /// Like `loadStored`, but an unreadable keychain or an unreadable stored blob throws, while an
    /// empty keychain still returns no accounts.
    func loadStoredOrThrow() throws -> StoredSessions {
        var unreadable: (any Error)?
        if let data = try keychainClient.load(Self.storageKey) {
            do {
                return try JSONDecoder().decode(StoredSessions.self, from: data)
            } catch {
                unreadable = error
            }
        }
        // Migration: fold a legacy single session into the new shape. An unreadable
        // stored blob is only replaced by a valid legacy session, and that is logged; the old key
        // goes only once the new set is safely saved.
        if let legacyData = try keychainClient.load(Self.legacyStorageKey),
           let legacy = try? JSONDecoder().decode(SessionCredentials.self, from: legacyData)
        {
            var migrated = StoredSessions()
            migrated.upsert(legacy)
            if unreadable != nil {
                Self.logger.notice("Replaced an unreadable stored session set with the legacy session")
            }
            if (try? saveStored(migrated)) != nil {
                try? keychainClient.delete(Self.legacyStorageKey)
            }
            return migrated
        }
        if let unreadable {
            throw unreadable
        }
        return StoredSessions()
    }

    /// The set a change starts from. A keychain that can't be read throws, so a change never
    /// saves over accounts it could not see; a stored blob that no longer decodes is replaced.
    private func loadForChange() throws -> StoredSessions {
        do {
            return try loadStoredOrThrow()
        } catch is DecodingError {
            return StoredSessions()
        }
    }

    private func saveStored(_ stored: StoredSessions) throws {
        let data = try JSONEncoder().encode(stored)
        try keychainClient.save(Self.storageKey, data)
    }

    // MARK: Mutations

    /// An addition leaves the account on screen active, with its cookie, until `setActive`.
    @discardableResult
    func persist(_ credentials: SessionCredentials, isAddition: Bool = false) throws -> SessionCredentials {
        var stored = try loadForChange()
        let activeID = stored.active?.accountID
        var credentials = credentials
        if let known = stored.session(of: credentials.userID, on: credentials.serverBaseURL) {
            credentials.username = known.username
        } else if credentials.userID != nil, stored.session(id: credentials.accountID)?.userID != nil {
            throw AuthClientError.accountNameInUse
        }
        stored.upsert(credentials)
        let staysInactive = isAddition && activeID != nil && activeID != credentials.accountID
        if staysInactive {
            stored.activeID = activeID
        }
        try saveStored(stored)
        if !staysInactive {
            install(credentials)
        }
        return credentials
    }

    func allSessions() -> [SessionCredentials] {
        loadStored().sessions
    }

    func activeCredentials() -> SessionCredentials? {
        loadStored().active
    }

    /// Makes `id` the active account and installs its cookie. Returns the now-active credentials,
    /// or `nil` if the id is unknown. Throws when the set can't be read.
    @discardableResult
    func setActive(id: String) throws -> SessionCredentials? {
        var stored = try loadForChange()
        guard let target = stored.session(id: id) else { return nil }
        stored.activeID = id
        try saveStored(stored)
        install(target)
        return target
    }

    /// Removes one account, dropping its cookie, and returns whatever account is active afterwards
    /// (the caller uses `nil` to fall back to the login screen).
    /// Throws when the set can't be read, so an unreadable keychain never reads as "none left".
    @discardableResult
    func remove(id: String) throws -> SessionCredentials? {
        try remove(id: id, from: loadForChange())
    }

    private func remove(id: String, from stored: StoredSessions) throws -> SessionCredentials? {
        var stored = stored
        let removed = stored.session(id: id)
        stored.remove(id: id)
        try saveStored(stored)
        if let removed {
            deleteCookies(serverURL: removed.serverBaseURL)
        }
        if let active = stored.active {
            install(active)
            return active
        }
        return nil
    }

    func lock(where shouldLock: (SessionCredentials) -> Bool) throws -> [SessionCredentials] {
        var stored = try loadForChange()
        let unlocked = stored.lock(where: shouldLock)
        guard !unlocked.isEmpty else { return [] }
        try saveStored(stored)
        for session in unlocked {
            deleteCookies(serverURL: session.serverBaseURL)
        }
        if let active = stored.active {
            install(active)
        }
        return unlocked
    }

    func setRequireSignIn(_ requireSignIn: RequireSignIn?, id: String) throws {
        var stored = try loadForChange()
        stored.setRequireSignIn(requireSignIn, id: id)
        try saveStored(stored)
    }

    func setProfile(of user: User, id: String) throws {
        var stored = try loadForChange()
        stored.setProfile(of: user, id: id)
        try saveStored(stored)
    }

    /// Session expiry / 401 teardown of the active account only: drops it and switches to the next
    /// remaining account if there is one. Returns the new active account, or `nil` when none left.
    /// Throws when the set can't be read, so an unreadable keychain never reads as "none left".
    @discardableResult
    func clearActive() throws -> SessionCredentials? {
        let stored = try loadForChange()
        guard let active = stored.active else {
            clearAll()
            return nil
        }
        return try remove(id: active.accountID, from: stored)
    }

    /// Full teardown: every account signed out (or a hard reset). Clears the Keychain set and all
    /// of its cookies from `HTTPCookieStorage`.
    func clearAll() {
        let stored = try? loadStoredOrThrow()
        try? keychainClient.delete(Self.storageKey)
        try? keychainClient.delete(Self.legacyStorageKey)
        guard let stored else {
            // The servers are unknown when the set can't be read, so no session cookie may stay.
            cookieStorage.removeCookies(since: .distantPast)
            return
        }
        for session in stored.sessions {
            deleteCookies(serverURL: session.serverBaseURL)
        }
    }

    // MARK: Cookie install

    func install(_ credentials: SessionCredentials) {
        guard !credentials.isLocked, let cookie = credentials.httpCookie else { return }
        adopt([cookie], serverURL: credentials.serverBaseURL)
    }

    func adopt(_ cookies: [HTTPCookie], serverURL: URL) {
        cookieStorage.cookieAcceptPolicy = .always
        let names = Set(cookies.map(\.name))
        for stale in cookieStorage.cookies(for: serverURL) ?? [] where names.contains(stale.name) {
            cookieStorage.deleteCookie(stale)
        }
        for cookie in cookies {
            cookieStorage.setCookie(cookie)
        }
    }

    func discardUnstoredSession(serverURL: URL) {
        deleteCookies(serverURL: serverURL)
        if let active = activeCredentials() {
            install(active)
        }
    }

    private func deleteCookies(serverURL: URL) {
        guard let cookies = cookieStorage.cookies(for: serverURL) else { return }
        for cookie in cookies {
            cookieStorage.deleteCookie(cookie)
        }
    }
}
