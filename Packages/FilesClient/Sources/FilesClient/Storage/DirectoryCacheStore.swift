import CoreModels
import Dependencies
import Foundation
import NXTFoundation
import Synchronization

public struct DirectoryCacheStore: Sendable {
    public var read: @Sendable (_ serverURL: URL, _ path: String) -> CachedDirectory?
    /// When `path` was last written, from the entry's file timestamp: a cheap freshness probe
    /// (one `stat`, no decode) for deciding whether a background prefetch is worth doing.
    public var lastWrittenAt: @Sendable (_ serverURL: URL, _ path: String) -> Date?
    /// Stores `result` as the listing for `path`, stamped `fetchedAt` and tagged `etag`, then
    /// evicts the oldest entries if the cache is over its cap.
    public let write: @Sendable (
        _ serverURL: URL, _ path: String, _ result: BrowseResult, _ etag: String?, _ fetchedAt: Date
    ) -> Void
    public let touch: @Sendable (
        _ serverURL: URL, _ path: String, _ expectedETag: String?, _ fetchedAt: Date
    ) -> Void
    public var remove: @Sendable (_ serverURL: URL, _ path: String) -> Void
    /// Drops every entry, e.g. from a "Clear offline cache" settings action or on sign out.
    public var clearAll: @Sendable () -> Void
    /// Total bytes currently on disk, for a settings display.
    public var totalSizeBytes: @Sendable () -> Int64
    /// Drops only the entries of one account scope, for removing a single account while others
    /// stay signed in.
    public var clearScope: @Sendable (_ scope: String) -> Void
    var bindToScope: (@Sendable (_ scope: String) -> DirectoryCacheStore)?

    public init(
        read: @escaping @Sendable (URL, String) -> CachedDirectory?,
        lastWrittenAt: @escaping @Sendable (URL, String) -> Date?,
        write: @escaping @Sendable (URL, String, BrowseResult, String?, Date) -> Void,
        touch: @escaping @Sendable (URL, String, String?, Date) -> Void,
        remove: @escaping @Sendable (URL, String) -> Void,
        clearAll: @escaping @Sendable () -> Void,
        totalSizeBytes: @escaping @Sendable () -> Int64,
        clearScope: @escaping @Sendable (String) -> Void = { _ in },
        bindToScope: (@Sendable (String) -> DirectoryCacheStore)? = nil
    ) {
        self.clearScope = clearScope
        self.bindToScope = bindToScope
        self.read = read
        self.lastWrittenAt = lastWrittenAt
        self.write = write
        self.touch = touch
        self.remove = remove
        self.clearAll = clearAll
        self.totalSizeBytes = totalSizeBytes
    }
}

public extension DirectoryCacheStore {
    func read(serverURL: URL, path: String) -> CachedDirectory? {
        read(serverURL, path)
    }

    func lastWrittenAt(serverURL: URL, path: String) -> Date? {
        lastWrittenAt(serverURL, path)
    }

    func write(serverURL: URL, path: String, result: BrowseResult, etag: String?, fetchedAt: Date) {
        write(serverURL, path, result, etag, fetchedAt)
    }

    func touch(serverURL: URL, path: String, expectedETag: String?, fetchedAt: Date) {
        touch(serverURL, path, expectedETag, fetchedAt)
    }

    func remove(serverURL: URL, path: String) {
        remove(serverURL, path)
    }

    func clear(scope: String) {
        clearScope(scope)
    }

    func bound(to scope: String) -> DirectoryCacheStore {
        bindToScope?(scope) ?? self
    }
}

extension DirectoryCacheStore: DependencyKey {
    private enum Constants {
        static let directoryName = CacheLayout.directoryCacheName
        static let fileExtension = CacheLayout.jsonFileExtension
        static let maxEntries = 4000
        static let maxTotalBytes: Int64 = .init(40 * ByteSize.mebibyte)
        static let maxEntryBytes = 2 * ByteSize.mebibyte
        static let maxEntryItems = 20_000
    }

    final class Storage: @unchecked Sendable {
        private let lock = NSLock()
        private let fileManager = FileManager.default
        private let rootOverride: URL?
        private let maxEntries: Int
        private let maxTotalBytes: Int64

        init(
            rootOverride: URL? = nil,
            maxEntries: Int = Constants.maxEntries,
            maxTotalBytes: Int64 = Constants.maxTotalBytes
        ) {
            self.rootOverride = rootOverride
            self.maxEntries = maxEntries
            self.maxTotalBytes = maxTotalBytes
        }

        private lazy var cacheDirectory = ProtectedCacheDirectory(
            name: Constants.directoryName, base: rootOverride, fileExtension: Constants.fileExtension
        )

        private var directory: URL? {
            cacheDirectory?.url
        }

        private func fileURL(scope: String, serverURL: URL, path: String) -> URL? {
            guard let directory else { return nil }
            let normalizedPath = path.trimmingCharacters(in: CacheLayout.pathTrimCharacters)
            let key = CacheLayout.key(scope, serverURL.absoluteString, normalizedPath)
            let name = key.sha256Hex()
            return directory
                .appendingPathComponent(CacheAccountScope.scopedFileName(name, scope: scope))
                .appendingPathExtension(Constants.fileExtension)
        }

        func read(scope: String, serverURL: URL, path: String) -> CachedDirectory? {
            lock.withLock {
                guard
                    let fileURL = fileURL(scope: scope, serverURL: serverURL, path: path),
                    let data = try? Data(contentsOf: fileURL),
                    let cached = try? JSONDecoder.cache.decode(CachedDirectory.self, from: data)
                else { return nil }
                guard cached.schemaVersion == CachedDirectory.currentSchemaVersion else {
                    try? fileManager.removeItem(at: fileURL)
                    return nil
                }
                return cached
            }
        }

        func lastWrittenAt(scope: String, serverURL: URL, path: String) -> Date? {
            lock.withLock {
                guard let fileURL = fileURL(scope: scope, serverURL: serverURL, path: path) else { return nil }
                return try? fileURL.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
            }
        }

        func write(scope: String, serverURL: URL, path: String, entry: CachedDirectory) {
            lock.withLock {
                guard let fileURL = fileURL(scope: scope, serverURL: serverURL, path: path) else { return }
                guard entry.items.count <= Constants.maxEntryItems else {
                    try? fileManager.removeItem(at: fileURL)
                    return
                }
                guard let data = try? JSONEncoder.cache.encode(entry)
                else { return }
                guard data.count <= Constants.maxEntryBytes else {
                    try? fileManager.removeItem(at: fileURL)
                    return
                }
                try? cacheDirectory?.write(data, to: fileURL, maxEntries: maxEntries, maxTotalBytes: maxTotalBytes)
            }
        }

        func touch(scope: String, serverURL: URL, path: String, expectedETag: String?, fetchedAt: Date) {
            lock.withLock {
                guard
                    let fileURL = fileURL(scope: scope, serverURL: serverURL, path: path),
                    let data = try? Data(contentsOf: fileURL),
                    let current = try? JSONDecoder.cache.decode(CachedDirectory.self, from: data),
                    current.etag == expectedETag,
                    let encoded = try? JSONEncoder.cache.encode(current.refreshed(at: fetchedAt)) else { return }
                try? cacheDirectory?.write(encoded, to: fileURL, maxEntries: maxEntries, maxTotalBytes: maxTotalBytes)
            }
        }

        func remove(scope: String, serverURL: URL, path: String) {
            lock.withLock {
                guard let fileURL = fileURL(scope: scope, serverURL: serverURL, path: path) else { return }
                try? fileManager.removeItem(at: fileURL)
            }
        }

        func clearAll() {
            lock.withLock {
                cacheDirectory?.removeAll()
            }
        }

        func clear(scope: String) {
            lock.withLock {
                cacheDirectory?.removeEntries(withPrefix: CacheAccountScope.namePrefix(for: scope))
            }
        }

        func totalSizeBytes(scope: String) -> Int64 {
            lock.withLock {
                cacheDirectory?.totalSizeBytes(withPrefix: CacheAccountScope.namePrefix(for: scope)) ?? 0
            }
        }

        func asStore(scope pinnedScope: String? = nil) -> DirectoryCacheStore {
            @Sendable func resolved() -> String {
                pinnedScope ?? CacheAccountScope.current
            }
            return DirectoryCacheStore(
                read: { self.read(scope: resolved(), serverURL: $0, path: $1) },
                lastWrittenAt: { self.lastWrittenAt(scope: resolved(), serverURL: $0, path: $1) },
                write: { self.write(
                    scope: resolved(),
                    serverURL: $0,
                    path: $1,
                    entry: CachedDirectory($2, etag: $3, fetchedAt: $4)
                ) },
                touch: { self.touch(scope: resolved(), serverURL: $0, path: $1, expectedETag: $2, fetchedAt: $3) },
                remove: { self.remove(scope: resolved(), serverURL: $0, path: $1) },
                clearAll: { self.clearAll() },
                totalSizeBytes: { self.totalSizeBytes(scope: resolved()) },
                clearScope: { self.clear(scope: $0) },
                bindToScope: { self.asStore(scope: $0) }
            )
        }
    }

    /// A real on disk store rooted under `rootDirectory` instead of Application Support, so
    /// tests can exercise persistence and eviction in a temp directory.
    static func onDisk(
        rootDirectory: URL? = nil,
        maxEntries: Int = Constants.maxEntries,
        maxTotalBytes: Int64 = Constants.maxTotalBytes
    ) -> DirectoryCacheStore {
        let storage = Storage(rootOverride: rootDirectory, maxEntries: maxEntries, maxTotalBytes: maxTotalBytes)
        return storage.asStore()
    }

    public static let liveValue: DirectoryCacheStore = Storage().asStore()

    public static let previewValue = DirectoryCacheStore.testValue

    /// A store that never returns cached content and drops every write. `lastWrittenAt`
    /// reports "just now" so a background prefetch treats everything as fresh and stays out
    /// of a test's way; tests that exercise caching or prefetch override the closures they
    /// care about.
    public static let testValue = DirectoryCacheStore(
        read: { _, _ in nil },
        lastWrittenAt: { _, _ in Date() },
        write: { _, _, _, _, _ in },
        touch: { _, _, _, _ in },
        remove: { _, _ in },
        clearAll: {},
        totalSizeBytes: { 0 }
    )

    /// An in memory store for tests: reads see prior writes. Unbound calls use `scope`, not the process
    /// wide scope, so parallel tests never see each other's entries. `FilesClient.live` binds its
    /// `activeScope()`, so a store seeded directly is visible to a live client whose scope source returns
    /// the same value (the default `""` matches a test that never sets a scope).
    public static func inMemory(scope: String = "") -> DirectoryCacheStore {
        inMemory(box: InMemoryBox(), scope: scope)
    }

    private static func inMemory(box: InMemoryBox, scope: String) -> DirectoryCacheStore {
        DirectoryCacheStore(
            read: { box.read(scope: scope, serverURL: $0, path: $1) },
            lastWrittenAt: { box.read(scope: scope, serverURL: $0, path: $1)?.fetchedAt },
            write: { box.write(
                scope: scope,
                serverURL: $0,
                path: $1,
                entry: CachedDirectory($2, etag: $3, fetchedAt: $4)
            ) },
            touch: { box.touch(scope: scope, serverURL: $0, path: $1, expectedETag: $2, fetchedAt: $3) },
            remove: { box.remove(scope: scope, serverURL: $0, path: $1) },
            clearAll: { box.clearAll() },
            totalSizeBytes: { 0 },
            clearScope: { box.clear(scope: $0) },
            bindToScope: { inMemory(box: box, scope: $0) }
        )
    }

    private final class InMemoryBox: Sendable {
        private let entries = Mutex<[String: CachedDirectory]>([:])

        private func key(_ scope: String, _ serverURL: URL, _ path: String) -> String {
            CacheLayout.key(
                scope,
                serverURL.absoluteString,
                path.trimmingCharacters(in: CacheLayout.pathTrimCharacters)
            )
        }

        func read(scope: String, serverURL: URL, path: String) -> CachedDirectory? {
            entries.withLock { entries in
                entries[key(scope, serverURL, path)]
            }
        }

        func write(scope: String, serverURL: URL, path: String, entry: CachedDirectory) {
            entries.withLock { entries in
                entries[key(scope, serverURL, path)] = entry
            }
        }

        func touch(scope: String, serverURL: URL, path: String, expectedETag: String?, fetchedAt: Date) {
            entries.withLock { entries in
                let entryKey = key(scope, serverURL, path)
                guard let current = entries[entryKey], current.etag == expectedETag else { return }
                entries[entryKey] = current.refreshed(at: fetchedAt)
            }
        }

        func remove(scope: String, serverURL: URL, path: String) {
            entries.withLock { entries in
                entries[key(scope, serverURL, path)] = nil
            }
        }

        func clear(scope: String) {
            entries.withLock { entries in
                let prefix = CacheLayout.keyPrefix(for: scope)
                entries = entries.filter { !$0.key.hasPrefix(prefix) }
            }
        }

        func clearAll() {
            entries.withLock { entries in
                entries.removeAll()
            }
        }
    }
}

public extension DependencyValues {
    var directoryCacheStore: DirectoryCacheStore {
        get { self[DirectoryCacheStore.self] }
        set { self[DirectoryCacheStore.self] = newValue }
    }
}

private extension JSONDecoder {
    static var cache: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}

private extension JSONEncoder {
    static var cache: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}
