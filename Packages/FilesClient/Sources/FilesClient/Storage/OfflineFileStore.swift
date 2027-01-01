import CoreModels
import Dependencies
import Foundation
import Synchronization

/// Feature facing handle to the durable offline store. Reads (`localURL`) are also done inside
/// `FilesService` so `previewFile`, `downloadRawFile` and streaming serve a pinned copy transparently;
/// this dependency covers what a feature drives directly: the pinned manifest, the total size for the
/// Settings display, and the session boundary wipe.
public struct OfflineFileStore: Sendable {
    public var localURL: @Sendable (_ item: FileItem) -> URL?
    /// A pinned copy for `item`'s path regardless of the `dateModified|size` staleness check. For
    /// callers that open a file from a placeholder `FileItem` with no real metadata (a search or a
    /// Favorites direct open), where the strict `localURL` check can't match: the pinned copy is the
    /// user's intended offline file, so it's served over streaming rather than failing offline.
    public var localURLIgnoringStaleness: @Sendable (_ item: FileItem) -> URL?
    public var pinnedRoots: @Sendable () -> [OfflinePinnedRoot]
    public var updatePinnedRoots: @Sendable (
        _ change: ([OfflinePinnedRoot]) -> [OfflinePinnedRoot]
    ) -> [OfflinePinnedRoot]
    public var totalSizeBytes: @Sendable () -> Int64
    public var pinnedRootUsages: @Sendable () -> [OfflinePinnedRootUsage]
    /// Takes one path off the device (manifest + its slots): a pin comes off, and a file or folder kept
    /// through a pinned folder is left out of it while the folder stays pinned.
    public let removeRoot: @Sendable (_ path: String) -> Void
    public var followMove: @Sendable (_ oldPath: String, _ newPath: String) -> Void
    /// Prune the slots no pinned root covers any more. Never what the server deleted.
    public var reconcile: @Sendable () -> Void
    /// Every account's offline files. Session boundaries only.
    public var removeAll: @Sendable () -> Void
    /// Only the active account's offline files, for the Settings "Remove Offline Files" action.
    public var removeCurrentAccount: @Sendable () -> Void
    /// One named account's offline files, for removing an account while others stay signed in.
    public var removeAccount: @Sendable (_ scope: String) -> Void
    /// "A download was in progress" marker, for a resuming state after an app kill.
    public var setInterrupted: @Sendable (_ value: Bool) -> Void
    public var wasInterrupted: @Sendable () -> Bool
    /// When the last auto-sync ran, so foreground syncs can be throttled.
    public var lastAutoSyncAt: @Sendable () -> Date?
    public var setLastAutoSyncAt: @Sendable (_ date: Date) -> Void
    /// Size in bytes of the pinned copy for a path, or nil when none is stored. Lets the editor
    /// refuse an offline copy larger than its own cap before reading it.
    var localFileSize: @Sendable (_ path: String) -> Int64?
    /// The metadata a pinned file was saved with, so an item opened with none (a search hit) can match it.
    var copyMetadata: @Sendable (_ path: String) -> OfflineCopyMetadata?
    /// Keeps a pinned folder's listing with its files (written by the offline sync).
    public let saveListing: @Sendable (_ directory: CachedDirectory) -> Void
    /// A pinned folder's kept listing, for browsing it with no network.
    public var listing: @Sendable (_ path: String) -> CachedDirectory?

    init(
        localURL: @escaping @Sendable (FileItem) -> URL?,
        localURLIgnoringStaleness: @escaping @Sendable (FileItem) -> URL?,
        pinnedRoots: @escaping @Sendable () -> [OfflinePinnedRoot],
        updatePinnedRoots: @escaping @Sendable (
            ([OfflinePinnedRoot]) -> [OfflinePinnedRoot]
        ) -> [OfflinePinnedRoot],
        totalSizeBytes: @escaping @Sendable () -> Int64,
        pinnedRootUsages: @escaping @Sendable () -> [OfflinePinnedRootUsage],
        removeRoot: @escaping @Sendable (String) -> Void,
        followMove: @escaping @Sendable (String, String) -> Void = { _, _ in },
        reconcile: @escaping @Sendable () -> Void,
        removeAll: @escaping @Sendable () -> Void,
        removeCurrentAccount: @escaping @Sendable () -> Void,
        removeAccount: @escaping @Sendable (String) -> Void = { _ in },
        setInterrupted: @escaping @Sendable (Bool) -> Void,
        wasInterrupted: @escaping @Sendable () -> Bool,
        lastAutoSyncAt: @escaping @Sendable () -> Date?,
        setLastAutoSyncAt: @escaping @Sendable (Date) -> Void,
        localFileSize: @escaping @Sendable (String) -> Int64? = { _ in nil },
        copyMetadata: @escaping @Sendable (String) -> OfflineCopyMetadata? = { _ in nil },
        saveListing: @escaping @Sendable (CachedDirectory) -> Void = { _ in },
        listing: @escaping @Sendable (String) -> CachedDirectory? = { _ in nil }
    ) {
        self.localURL = localURL
        self.localURLIgnoringStaleness = localURLIgnoringStaleness
        self.pinnedRoots = pinnedRoots
        self.updatePinnedRoots = updatePinnedRoots
        self.totalSizeBytes = totalSizeBytes
        self.pinnedRootUsages = pinnedRootUsages
        self.removeRoot = removeRoot
        self.followMove = followMove
        self.reconcile = reconcile
        self.removeAll = removeAll
        self.removeCurrentAccount = removeCurrentAccount
        self.removeAccount = removeAccount
        self.setInterrupted = setInterrupted
        self.wasInterrupted = wasInterrupted
        self.lastAutoSyncAt = lastAutoSyncAt
        self.setLastAutoSyncAt = setLastAutoSyncAt
        self.localFileSize = localFileSize
        self.copyMetadata = copyMetadata
        self.saveListing = saveListing
        self.listing = listing
    }
}

public extension OfflineFileStore {
    /// `item` as the pinned copy knows it: a file opened from a search hit has no real size or date, so
    /// it could never match the copy kept offline. With the copy's own size and date it does, and the
    /// copy opens first, online or not. An item with no pinned copy comes back unchanged.
    func matchingPinnedCopy(_ item: FileItem) -> FileItem {
        guard !item.isDirectory, let metadata = copyMetadata(item.id) else { return item }
        return item.changing(dateModified: metadata.dateModified, size: metadata.size)
    }

    func unmeasuredUsage(of root: OfflinePinnedRoot) -> OfflinePinnedRootUsage {
        let copy = root.isDirectory ? nil : copyMetadata(root.path)
        return OfflinePinnedRootUsage(root: root, sizeBytes: copy?.size, copy: copy)
    }

    func setPinnedRoots(_ roots: [OfflinePinnedRoot]) {
        _ = updatePinnedRoots { _ in roots }
    }

    /// The pinned folder that keeps `path` on the device, the nearest one when folders nest; nil when
    /// no pinned folder covers it.
    func coveringRoot(of path: String) -> String? {
        pinnedRoots().coveringRoot(of: path)?.path
    }

    /// This store with every call made under `scope`, so work that started for one account keeps
    /// reading and writing that account's offline files after the active account changes.
    func pinned(to scope: String) -> OfflineFileStore {
        let store = self
        return OfflineFileStore(
            localURL: { item in CacheAccountScope.withPinned(scope) { store.localURL(item) } },
            localURLIgnoringStaleness: { item in
                CacheAccountScope.withPinned(scope) { store.localURLIgnoringStaleness(item) }
            },
            pinnedRoots: { CacheAccountScope.withPinned(scope) { store.pinnedRoots() } },
            updatePinnedRoots: { change in CacheAccountScope.withPinned(scope) { store.updatePinnedRoots(change) } },
            totalSizeBytes: { CacheAccountScope.withPinned(scope) { store.totalSizeBytes() } },
            pinnedRootUsages: { CacheAccountScope.withPinned(scope) { store.pinnedRootUsages() } },
            removeRoot: { path in CacheAccountScope.withPinned(scope) { store.removeRoot(path) } },
            followMove: { from, to in CacheAccountScope.withPinned(scope) { store.followMove(from, to) } },
            reconcile: { CacheAccountScope.withPinned(scope) { store.reconcile() } },
            removeAll: store.removeAll,
            removeCurrentAccount: { CacheAccountScope.withPinned(scope) { store.removeCurrentAccount() } },
            removeAccount: store.removeAccount,
            setInterrupted: { value in CacheAccountScope.withPinned(scope) { store.setInterrupted(value) } },
            wasInterrupted: { CacheAccountScope.withPinned(scope) { store.wasInterrupted() } },
            lastAutoSyncAt: { CacheAccountScope.withPinned(scope) { store.lastAutoSyncAt() } },
            setLastAutoSyncAt: { date in CacheAccountScope.withPinned(scope) { store.setLastAutoSyncAt(date) } },
            localFileSize: { path in CacheAccountScope.withPinned(scope) { store.localFileSize(path) } },
            copyMetadata: { path in CacheAccountScope.withPinned(scope) { store.copyMetadata(path) } },
            saveListing: { directory in CacheAccountScope.withPinned(scope) { store.saveListing(directory) } },
            listing: { path in CacheAccountScope.withPinned(scope) { store.listing(path) } }
        )
    }
}

extension OfflineFileStore: DependencyKey {
    public static let liveValue = OfflineFileStore(
        localURL: { OfflineCache.localURL(for: $0) },
        localURLIgnoringStaleness: { OfflineCache.localURL(forPath: $0.id) },
        pinnedRoots: { OfflineCache.pinnedRoots() },
        updatePinnedRoots: { OfflineCache.updatePinnedRoots($0) },
        totalSizeBytes: { OfflineCache.totalSizeBytes() },
        pinnedRootUsages: { OfflineCache.pinnedRootUsages() },
        removeRoot: { OfflineCache.removeRoot(path: $0) },
        followMove: { OfflineCache.followMove(from: $0, to: $1) },
        reconcile: { OfflineCache.reconcile() },
        removeAll: { OfflineCache.removeAll() },
        removeCurrentAccount: { OfflineCache.removeScope(CacheAccountScope.current) },
        removeAccount: { OfflineCache.removeScope($0) },
        setInterrupted: { OfflineCache.setInterrupted($0) },
        wasInterrupted: { OfflineCache.wasInterrupted() },
        lastAutoSyncAt: { OfflineCache.lastAutoSyncAt() },
        setLastAutoSyncAt: { OfflineCache.setLastAutoSyncAt($0) },
        localFileSize: { OfflineCache.localFileSize(forPath: $0) },
        copyMetadata: { OfflineCache.copyMetadata(forPath: $0) },
        saveListing: { OfflineCache.saveListing($0) },
        listing: { OfflineCache.listing(forPath: $0) }
    )

    /// No pinned files, no manifest: tests that exercise the offline read path inject a seeded
    /// variant instead (see `.inMemory`).
    public static let testValue = OfflineFileStore(
        localURL: { _ in nil },
        localURLIgnoringStaleness: { _ in nil },
        pinnedRoots: { [] },
        updatePinnedRoots: { _ in [] },
        totalSizeBytes: { 0 },
        pinnedRootUsages: { [] },
        removeRoot: { _ in },
        reconcile: {},
        removeAll: {},
        removeCurrentAccount: {},
        setInterrupted: { _ in },
        wasInterrupted: { false },
        lastAutoSyncAt: { nil },
        setLastAutoSyncAt: { _ in }
    )

    public static let previewValue = OfflineFileStore.testValue

    /// An in-memory store for tests: `setPinnedRoots` is readable back through `pinnedRoots`, and a
    /// caller can seed `localURL` hits by path.
    public static func inMemory(
        localURLs: [String: URL] = [:], copyMetadata: [String: OfflineCopyMetadata] = [:]
    ) -> OfflineFileStore {
        let box = InMemoryBox(localURLs: localURLs)
        return OfflineFileStore(
            localURL: { box.localURL(for: $0.id) },
            localURLIgnoringStaleness: { box.localURL(for: $0.id) },
            pinnedRoots: { box.pinnedRoots() },
            updatePinnedRoots: { box.updatePinnedRoots($0) },
            totalSizeBytes: { 0 },
            pinnedRootUsages: {
                box.pinnedRoots().map { OfflinePinnedRootUsage(root: $0, sizeBytes: 0, copy: copyMetadata[$0.path]) }
            },
            removeRoot: { box.removeRoot(path: $0) },
            followMove: { from, to in _ = box.updatePinnedRoots { $0.followingMove(from: from, to: to) } },
            reconcile: {},
            removeAll: { box.removeAll() },
            removeCurrentAccount: { box.removeAll() },
            setInterrupted: { box.setInterrupted($0) },
            wasInterrupted: { box.wasInterrupted() },
            lastAutoSyncAt: { box.lastAutoSyncAt() },
            setLastAutoSyncAt: { box.setLastAutoSyncAt($0) },
            copyMetadata: { copyMetadata[$0] },
            saveListing: { box.saveListing($0) },
            listing: { box.listing($0) }
        )
    }

    private final class InMemoryBox: Sendable {
        private let state = Mutex(InMemoryState())
        private let localURLs: [String: URL]

        init(localURLs: [String: URL]) {
            self.localURLs = localURLs
        }

        func localURL(for path: String) -> URL? {
            localURLs[path]
        }

        func pinnedRoots() -> [OfflinePinnedRoot] {
            state.withLock { $0.roots }
        }

        func updatePinnedRoots(_ change: ([OfflinePinnedRoot]) -> [OfflinePinnedRoot]) -> [OfflinePinnedRoot] {
            state.withLock { state in
                let previous = state.roots
                state.roots = change(previous)
                return previous
            }
        }

        func removeRoot(path: String) {
            state.withLock { $0.roots = $0.roots.takingOff(path) }
        }

        func saveListing(_ directory: CachedDirectory) {
            state.withLock { $0.listings[directory.path] = directory }
        }

        func listing(_ path: String) -> CachedDirectory? {
            state.withLock { $0.listings[path] }
        }

        func removeAll() {
            state.withLock {
                $0.roots = []
                $0.listings = [:]
            }
        }

        func setInterrupted(_ value: Bool) {
            state.withLock { $0.interrupted = value }
        }

        func wasInterrupted() -> Bool {
            state.withLock { $0.interrupted }
        }

        func lastAutoSyncAt() -> Date? {
            state.withLock { $0.lastSync }
        }

        func setLastAutoSyncAt(_ date: Date) {
            state.withLock { $0.lastSync = date }
        }
    }
}

public extension DependencyValues {
    var offlineFileStore: OfflineFileStore {
        get { self[OfflineFileStore.self] }
        set { self[OfflineFileStore.self] = newValue }
    }
}

private struct InMemoryState {
    var roots: [OfflinePinnedRoot] = []
    var interrupted = false
    var lastSync: Date?
    var listings: [String: CachedDirectory] = [:]
}
