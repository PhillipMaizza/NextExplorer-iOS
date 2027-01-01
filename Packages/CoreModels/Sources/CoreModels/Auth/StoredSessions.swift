import Foundation

/// The Keychain persisted set of every signed in account plus which one is active, so the app
/// can keep multiple servers logged in at once and switch between them without reauthenticating.
/// Replaces the single session blob; a legacy single `SessionCredentials` is migrated into this
/// on first read (see `SessionCookieStore`).
public struct StoredSessions: Codable, Equatable, Sendable {
    public var sessions: [SessionCredentials]
    /// `accountID` of the active session, or `nil` when none remain (last account removed).
    public var activeID: String?

    public init(sessions: [SessionCredentials] = [], activeID: String? = nil) {
        self.sessions = sessions
        self.activeID = activeID
    }

    private struct Row: Decodable {
        let session: SessionCredentials?

        init(from decoder: Decoder) throws {
            session = try? SessionCredentials(from: decoder)
        }
    }

    private enum CodingKeys: String, CodingKey {
        case sessions, activeID
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let rows = try container.decode([Row].self, forKey: .sessions)
        sessions = rows.compactMap(\.session)
        activeID = try container.decodeIfPresent(String.self, forKey: .activeID)
        if sessions.isEmpty, !rows.isEmpty {
            throw DecodingError.dataCorruptedError(
                forKey: .sessions,
                in: container,
                debugDescription: "no readable session"
            )
        }
    }

    public var active: SessionCredentials? {
        guard let activeID else { return sessions.first }
        return sessions.first { $0.accountID == activeID } ?? sessions.first
    }

    public func session(id: String) -> SessionCredentials? {
        sessions.first { $0.accountID == id }
    }

    public func session(of userID: String?, on serverURL: URL) -> SessionCredentials? {
        guard let userID else { return nil }
        return sessions.first { $0.userID == userID && $0.serverBaseURL == serverURL }
    }

    /// Adds a new account or replaces an existing one with the same identity, then makes it active.
    public mutating func upsert(_ credentials: SessionCredentials) {
        if let index = sessions.firstIndex(where: { $0.accountID == credentials.accountID }) {
            var replacement = credentials
            replacement.requireSignIn = credentials.requireSignIn ?? sessions[index].requireSignIn
            sessions[index] = replacement
        } else {
            sessions.append(credentials)
        }
        activeID = credentials.accountID
    }

    public mutating func lock(where shouldLock: (SessionCredentials) -> Bool) -> [SessionCredentials] {
        var unlocked: [SessionCredentials] = []
        for index in sessions.indices where !sessions[index].isLocked && shouldLock(sessions[index]) {
            unlocked.append(sessions[index])
            sessions[index] = sessions[index].locked
        }
        return unlocked
    }

    public mutating func setRequireSignIn(_ requireSignIn: RequireSignIn?, id: String) {
        guard let index = sessions.firstIndex(where: { $0.accountID == id }) else { return }
        sessions[index].requireSignIn = requireSignIn
    }

    public mutating func setProfile(of user: User, id: String) {
        guard let index = sessions.firstIndex(where: { $0.accountID == id }) else { return }
        sessions[index].displayName = user.displayName
        sessions[index].isAdmin = user.isAdmin
        sessions[index].userID = user.id
    }

    /// Removes an account. If it was active, the first remaining account becomes active (or `nil`
    /// when none are left).
    public mutating func remove(id: String) {
        sessions.removeAll { $0.accountID == id }
        if activeID == id {
            activeID = sessions.first?.accountID
        }
    }
}
