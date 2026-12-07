#if DEBUG
    import AuthClient
    import CoreModels
    import Foundation

    final class MockSessionExpiry: @unchecked Sendable {
        private let lock = NSLock()
        private var rejected = false

        var isRejected: Bool {
            lock.lock(); defer { lock.unlock() }
            return rejected
        }

        func reject() {
            lock.lock(); defer { lock.unlock() }
            rejected = true
        }
    }

    final class MockSessionStore: @unchecked Sendable {
        private let lock = NSLock()
        private var stored: StoredSessions

        init(seed: [SessionCredentials]) {
            var s = StoredSessions()
            for credential in seed {
                s.upsert(credential)
            }
            stored = s
        }

        private func locked<T>(_ body: () -> T) -> T {
            lock.lock(); defer { lock.unlock() }
            return body()
        }

        func all() -> [SessionCredentials] {
            locked { stored.sessions }
        }

        func active() -> SessionCredentials? {
            locked { stored.active }
        }

        func activeID() -> String? {
            locked { stored.activeID }
        }

        func upsert(_ credential: SessionCredentials) {
            locked { stored.upsert(credential) }
        }

        func setActive(_ id: String) -> SessionCredentials? {
            locked {
                guard stored.session(id: id) != nil else { return nil }
                stored.activeID = id
                return stored.active
            }
        }

        func remove(_ id: String) -> SessionCredentials? {
            locked { stored.remove(id: id); return stored.active }
        }

        func clearActive() -> SessionCredentials? {
            locked {
                guard let active = stored.active else { return nil }
                stored.remove(id: active.accountID)
                return stored.active
            }
        }

        func clearAll() {
            locked { stored = StoredSessions() }
        }

        func lock(where shouldLock: (SessionCredentials) -> Bool) -> [SessionCredentials] {
            locked { stored.lock(where: shouldLock) }
        }

        func setRequireSignIn(_ requireSignIn: RequireSignIn?, id: String) {
            locked { stored.setRequireSignIn(requireSignIn, id: id) }
        }

        func setProfile(displayName: String?, isAdmin: Bool, id: String) {
            locked { stored.setProfile(displayName: displayName, isAdmin: isAdmin, id: id) }
        }
    }
#endif
