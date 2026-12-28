import Foundation
import Synchronization

/// Each account's pinned roots and run markers, kept in memory once read, so a reducer asking for
/// them never waits on the disk. A change lands in memory at once and is written behind it on one
/// serial queue, in the order the changes were made.
final class OfflineManifestState: Sendable {
    struct Entry {
        var roots: [OfflinePinnedRoot]?
        var isInterrupted: Bool?
        var lastSync: Date??
    }

    static let shared = OfflineManifestState()

    private let entries = Mutex<[String: Entry]>([:])
    private let writes = DispatchQueue(label: "OfflineManifestState.writes", qos: .utility)

    /// The cached value, or what `load` reads from disk the first time a scope is asked.
    func value<Value: Sendable>(
        _ key: WritableKeyPath<Entry, Value?>,
        scope: String,
        load: () throws -> Value
    ) rethrows -> Value {
        try entries.withLock { entries in
            if let cached = entries[scope, default: Entry()][keyPath: key] {
                return cached
            }
            let loaded = try load()
            entries[scope, default: Entry()][keyPath: key] = loaded
            return loaded
        }
    }

    /// Records `value` and queues `persist` while holding the lock, so disk order matches memory order.
    func set<Value: Sendable>(
        _ key: WritableKeyPath<Entry, Value?>,
        _ value: Value,
        scope: String,
        persist: @escaping @Sendable () -> Void
    ) {
        entries.withLock { entries in
            entries[scope, default: Entry()][keyPath: key] = value
            writes.async(execute: persist)
        }
    }

    func update<Value: Sendable>(
        _ key: WritableKeyPath<Entry, Value?>,
        scope: String,
        load: () throws -> Value,
        change: (Value) -> Value,
        persist: @escaping @Sendable (Value) -> Void
    ) rethrows -> Value {
        try entries.withLock { entries in
            let previous = try entries[scope, default: Entry()][keyPath: key] ?? load()
            let updated = change(previous)
            entries[scope, default: Entry()][keyPath: key] = updated
            writes.async { persist(updated) }
            return previous
        }
    }

    /// Runs `remove` after every queued write, so none lands after it, and forgets the cached values
    /// of `scope`, or of every scope when nil, under the same lock so no read sees them in between.
    /// A queued `persist` must never take `entries`, or this would deadlock.
    func remove(scope: String?, _ remove: () -> Void) {
        entries.withLock { entries in
            writes.sync(execute: remove)
            if let scope {
                entries[scope] = nil
            } else {
                entries = [:]
            }
        }
    }

    func flush() {
        writes.sync {}
    }
}
