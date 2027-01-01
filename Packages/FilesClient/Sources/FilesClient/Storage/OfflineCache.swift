import CoreModels
import Dependencies
import Foundation
import NXTFoundation
import Synchronization

/// Filesystem layout for the durable offline store, shared by `OfflineFileStore` (the feature
/// facing dependency) and `FilesService` (the offline first read path + the download writer). Unlike
/// the ephemeral `PreviewCache` under `Caches`, offline pins live under Application Support so the OS
/// never purges them under storage pressure, and the app's own LRU evictor never touches them: a
/// pinned file must still be there when the user is offline.
///
/// Everything is scoped by `CacheAccountScope.current` (or the scope an operation captured when it started), so two
/// accounts on one device never serve or count each other's pinned files. `removeAll` drops every scope at
/// once, for the session boundary clears.
enum OfflineCache {
    struct Slot {
        let directory: URL
        let fileURL: URL
        let metaURL: URL
    }

    static let rootDirectoryName = "OfflineFiles"
    static let slotsDirectoryName = "slots"
    static let manifestFileName = "manifest.json"
    static let openFailureMessage = "Could not open the offline store."
    static let metaSidecarName = ".meta"
    /// Records the original item path in each slot so the store can map an opaque hashed slot back to
    /// its file, for per-root sizing, per-root removal and orphan reconciliation without a network walk.
    static let pathSidecarName = ".path"
    static let listingsDirectoryName = "listings"
    static let interruptedFileName = ".interrupted"
    static let lastSyncFileName = ".lastsync"

    static func root() -> URL? {
        StorageRoot.applicationSupport()?.appendingPathComponent(rootDirectoryName, isDirectory: true)
    }

    /// The current account's offline area. Created (and hardened: encrypted at rest, excluded from
    /// backup, since a pinned file is the user's data) on first use.
    static func scopeDirectory(create: Bool, scope: String = CacheAccountScope.current) -> URL? {
        guard let rootURL = root() else { return nil }
        let directory = rootURL.appendingPathComponent(scope.sha256Hex(), isDirectory: true)
        guard create else { return directory }
        return FileProtection.createHardenedDirectory(at: directory) ? directory : nil
    }

    private static func slotDirectory(
        forPath path: String,
        create: Bool,
        scope: String = CacheAccountScope.current
    ) -> URL? {
        guard let scopeURL = scopeDirectory(create: create, scope: scope) else { return nil }
        return scopeURL
            .appendingPathComponent(slotsDirectoryName, isDirectory: true)
            .appendingPathComponent(path.sha256Hex(), isDirectory: true)
    }

    private static func fileName(forPath path: String) -> String {
        dataFileName((path as NSString).lastPathComponent)
    }

    static func dataFileName(_ name: String) -> String {
        let safe = SafeFileName.component(name)
        return [metaSidecarName, pathSidecarName].contains(safe) ? "_" + safe : safe
    }

    static func metaValue(dateModified: Date, size: Int64) -> String {
        "\(dateModified.timeIntervalSince1970)|\(size)"
    }

    /// Slot (directory, the raw file, its staleness sidecar) for `item`. RAW images keep the
    /// original extension here (unlike the preview cache): offline pins download the verbatim file
    /// via `POST /api/download`, and `CGImageSource` decodes RAW natively.
    static func slot(
        for item: FileItem, create: Bool, scope: String = CacheAccountScope.current
    ) -> Slot? {
        guard let directory = slotDirectory(forPath: item.id, create: create, scope: scope) else { return nil }
        return Slot(
            directory: directory,
            fileURL: directory.appendingPathComponent(fileName(forPath: item.id)),
            metaURL: directory.appendingPathComponent(metaSidecarName)
        )
    }

    /// The pinned copy of `item` if present and still matching the server's `dateModified|size`,
    /// else nil. Pure disk check, no network.
    static func localURL(for item: FileItem, scope: String = CacheAccountScope.current) -> URL? {
        guard let slot = slot(for: item, create: false, scope: scope),
              FileManager.default.fileExists(atPath: slot.fileURL.path),
              let meta = try? String(contentsOf: slot.metaURL, encoding: .utf8),
              meta == metaValue(dateModified: item.dateModified, size: item.size)
        else { return nil }
        return slot.fileURL
    }

    /// The pinned copy for `path` regardless of freshness, for the offline text read path which has
    /// no `FileItem` to check the staleness sidecar against. Only consulted as an offline fallback.
    static func localURL(forPath path: String, scope: String = CacheAccountScope.current) -> URL? {
        guard let directory = slotDirectory(forPath: path, create: false, scope: scope) else { return nil }
        let fileURL = directory.appendingPathComponent(fileName(forPath: path))
        return FileManager.default.fileExists(atPath: fileURL.path) ? fileURL : nil
    }

    /// Lands the freshly downloaded bytes at `item`'s slot with a matching staleness sidecar,
    /// replacing any earlier copy. Every file carries the protection class, and a failed write leaves no half slot
    /// behind.
    static func store(downloadedURL: URL, item: FileItem, scope: String = CacheAccountScope.current) throws -> URL {
        guard let slot = slot(for: item, create: true, scope: scope) else {
            throw FilesClientError.decoding(openFailureMessage)
        }
        return try storeLock.withLock { _ in
            try FileManager.default.createDirectory(at: slot.directory, withIntermediateDirectories: true)
            let pathURL = slot.directory.appendingPathComponent(pathSidecarName)
            let hadCopy = FileManager.default.fileExists(atPath: slot.fileURL.path)
            do {
                try item.id.write(to: pathURL, atomically: true, encoding: .utf8)
                if hadCopy {
                    _ = try FileManager.default.replaceItemAt(slot.fileURL, withItemAt: downloadedURL)
                } else {
                    try FileManager.default.moveItem(at: downloadedURL, to: slot.fileURL)
                }
                try metaValue(dateModified: item.dateModified, size: item.size)
                    .write(to: slot.metaURL, atomically: true, encoding: .utf8)
            } catch {
                // A new slot without its files could never be listed, sized or removed; an earlier copy
                // stays, so a failed refresh never costs the file already kept.
                if !hadCopy {
                    slot.directory.removeQuietly()
                }
                throw error
            }
            FileProtection.apply(to: [slot.directory, slot.fileURL, slot.metaURL, pathURL])
            return slot.fileURL
        }
    }

    private static let storeLock = Mutex(())

    /// Total bytes of the actual downloaded files, from the slot data files only. Deliberately not a
    /// walk of the whole scope directory, which would also count the manifest, the per-slot `.meta` /
    /// `.path` sidecars and the `.lastsync` / `.interrupted` markers, so removing everything would
    /// still report a few stray metadata bytes.
    static func totalSizeBytes() -> Int64 {
        slotEntries().reduce(Int64(0)) { $0 + $1.size }
    }

    private static func slotExists(forPath path: String) -> Bool {
        guard let directory = slotDirectory(forPath: path, create: false) else { return false }
        return FileManager.default.fileExists(atPath: directory.appendingPathComponent(fileName(forPath: path)).path)
    }

    static func preloadManifest(scope: String) {
        CacheAccountScope.withPinned(scope) {
            _ = pinnedRoots()
            _ = wasInterrupted()
            _ = lastAutoSyncAt()
        }
    }

    static func pinnedRoots() -> [OfflinePinnedRoot] {
        (try? storedRoots()) ?? []
    }

    private static func storedRoots() throws -> [OfflinePinnedRoot] {
        let scope = CacheAccountScope.current
        return try OfflineManifestState.shared.value(\.roots, scope: scope) { try readPinnedRoots(scope: scope) }
    }

    private static func readPinnedRoots(scope: String) throws -> [OfflinePinnedRoot] {
        guard let directory = scopeDirectory(create: false, scope: scope) else { return [] }
        let manifestURL = directory.appendingPathComponent(manifestFileName)
        guard FileManager.default.fileExists(atPath: manifestURL.path) else { return rootsOfStoredFiles(scope: scope) }
        let data = try Data(contentsOf: manifestURL)
        if let roots = try? JSONDecoder().decode([OfflinePinnedRoot].self, from: data) {
            return roots
        }
        // Legacy manifest stored a flat `[String]` of paths; migrate by inferring directory from the
        // absence of a file slot (only files get their own slot; a folder pin has none).
        if let paths = try? JSONDecoder().decode([String].self, from: data) {
            return paths.map { OfflinePinnedRoot(path: $0, isDirectory: !slotExists(forPath: $0)) }
        }
        return rootsOfStoredFiles(scope: scope)
    }

    private static func rootsOfStoredFiles(scope: String) -> [OfflinePinnedRoot] {
        CacheAccountScope.withPinned(scope) {
            slotEntries().map { OfflinePinnedRoot(path: $0.path, isDirectory: false) }
        }
    }

    @discardableResult
    static func updatePinnedRoots(_ change: ([OfflinePinnedRoot]) -> [OfflinePinnedRoot]) -> [OfflinePinnedRoot] {
        let scope = CacheAccountScope.current
        return (try? OfflineManifestState.shared.update(
            \.roots,
            scope: scope,
            load: { try readPinnedRoots(scope: scope) },
            change: change,
            persist: { writePinnedRoots($0, scope: scope) }
        )) ?? []
    }

    private static func writePinnedRoots(_ roots: [OfflinePinnedRoot], scope: String) {
        guard let directory = scopeDirectory(create: true, scope: scope),
              let data = try? JSONEncoder().encode(roots) else { return }
        let manifestURL = directory.appendingPathComponent(manifestFileName)
        do {
            try data.write(to: manifestURL, options: .atomic)
            FileProtection.apply(to: manifestURL)
        } catch {
            manifestURL.removeQuietly()
        }
    }

    /// Wipes every account's offline files. Called only at genuine session boundaries (logout, full
    /// teardown, fresh sign in) where no other account stays active, mirroring the other cache
    /// stores' `clearAll`.
    static func removeAll() {
        OfflineManifestState.shared.remove(scope: nil) {
            guard let rootURL = root(), FileManager.default.fileExists(atPath: rootURL.path) else { return }
            rootURL.removeQuietly()
        }
    }

    /// Wipes one named account's offline files, for removing an account that is not (or no longer)
    /// the active scope while other accounts stay signed in.
    static func removeScope(_ scope: String) {
        OfflineManifestState.shared.remove(scope: scope) {
            guard let directory = scopeDirectory(create: false, scope: scope),
                  FileManager.default.fileExists(atPath: directory.path) else { return }
            directory.removeQuietly()
        }
    }

    private static func slotsRoot(create: Bool) -> URL? {
        scopeDirectory(create: create)?.appendingPathComponent(slotsDirectoryName, isDirectory: true)
    }

    /// Every stored slot as `(originalPath, sizeBytes)`, read from the `.path` sidecar and the slot's
    /// data file. Backs per-root sizing, per-root removal and orphan reconciliation.
    static func slotEntries() -> [(path: String, size: Int64)] {
        guard let slotsRoot = slotsRoot(create: false),
              let slotDirs = try? FileManager.default.contentsOfDirectory(
                  at: slotsRoot, includingPropertiesForKeys: nil
              )
        else { return [] }
        var entries: [(String, Int64)] = []
        for slotDir in slotDirs {
            guard let path = try? String(contentsOf: slotDir.appendingPathComponent(pathSidecarName), encoding: .utf8)
            else { continue }
            let contents = (try? FileManager.default.contentsOfDirectory(
                at: slotDir, includingPropertiesForKeys: [.fileSizeKey]
            )) ?? []
            let size = contents
                .filter { $0.lastPathComponent != metaSidecarName && $0.lastPathComponent != pathSidecarName }
                .reduce(Int64(0)) { $0 + ($1.fileByteCount ?? 0) }
            entries.append((path, size))
        }
        return entries
    }

    private static func listingsDirectory(create: Bool) -> URL? {
        scopeDirectory(create: create)?.appendingPathComponent(listingsDirectoryName, isDirectory: true)
    }

    /// A pinned folder's listing is kept with its files, so it can be browsed offline whether or not
    /// the shared listing cache (which evicts) still holds it.
    static func saveListing(_ directory: CachedDirectory) {
        guard let folder = listingsDirectory(create: true) else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        guard let data = try? JSONEncoder().encode(directory) else { return }
        let url = folder.appendingPathComponent(directory.path.sha256Hex() + ".json")
        try? data.write(to: url, options: .atomic)
        FileProtection.apply(to: [folder, url])
    }

    static func listing(forPath path: String) -> CachedDirectory? {
        guard let folder = listingsDirectory(create: false),
              let data = try? Data(contentsOf: folder.appendingPathComponent(path.sha256Hex() + ".json")),
              let directory = try? JSONDecoder().decode(CachedDirectory.self, from: data),
              directory.schemaVersion == CachedDirectory.currentSchemaVersion
        else { return nil }
        return directory
    }

    /// Drops the listings of folders no pin keeps any more (an unpinned root's folders, or one taken off).
    private static func pruneListings(roots: [OfflinePinnedRoot]) {
        guard let folder = listingsDirectory(create: false),
              let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        else { return }
        for file in files {
            let directory = (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(
                CachedDirectory.self,
                from: $0
            ) }
            guard let directory, roots.keeps(directory.path) else {
                file.removeQuietly()
                continue
            }
        }
    }

    static func pinnedRootUsages() -> [OfflinePinnedRootUsage] {
        let roots = pinnedRoots()
        let entries = slotEntries()
        return roots.map { root in
            let size = entries
                .filter { root.keeps($0.path) }
                .reduce(Int64(0)) { $0 + $1.size }
            let copy = root.isDirectory ? nil : copyMetadata(forPath: root.path)
            return OfflinePinnedRootUsage(root: root, sizeBytes: size, copy: copy)
        }
    }

    private static func removeSlot(forPath path: String) {
        guard let directory = slotDirectory(forPath: path, create: false) else { return }
        directory.removeQuietly()
    }

    /// Takes one path off the device: unpins it, or leaves it out of the pinned folder keeping it,
    /// then deletes any slots no pin keeps any more (freeing its disk unless another pin still keeps
    /// those files).
    static func removeRoot(path: String) {
        updatePinnedRoots { $0.takingOff(path) }
        reconcile()
    }

    static func followMove(from oldPath: String, to newPath: String) {
        guard let roots = try? storedRoots(), !roots.isEmpty else { return }
        for entry in slotEntries() {
            guard let path = entry.path.followingMove(from: oldPath, to: newPath) else { continue }
            moveSlot(from: entry.path, to: path)
        }
        let moved = roots.followingMove(from: oldPath, to: newPath)
        guard moved != roots else { return }
        updatePinnedRoots { $0.followingMove(from: oldPath, to: newPath) }
    }

    private static func moveSlot(from oldPath: String, to newPath: String) {
        guard let source = slotDirectory(forPath: oldPath, create: false),
              let destination = slotDirectory(forPath: newPath, create: false) else { return }
        storeLock.withLock { _ in
            let fileManager = FileManager.default
            destination.removeQuietly()
            do {
                try fileManager.moveItem(at: source, to: destination)
                let file = destination.appendingPathComponent(fileName(forPath: oldPath))
                let renamed = destination.appendingPathComponent(fileName(forPath: newPath))
                if file != renamed {
                    try fileManager.moveItem(at: file, to: renamed)
                }
                try newPath.write(
                    to: destination.appendingPathComponent(pathSidecarName), atomically: true, encoding: .utf8
                )
            } catch {
                destination.removeQuietly()
            }
        }
    }

    /// The server size and modified date the pinned copy of `path` was saved with, read from its
    /// staleness key; nil when none is stored or the key is unreadable.
    static func copyMetadata(forPath path: String) -> OfflineCopyMetadata? {
        guard let directory = slotDirectory(forPath: path, create: false),
              let meta = try? String(contentsOf: directory.appendingPathComponent(metaSidecarName), encoding: .utf8)
        else { return nil }
        let parts = meta.split(separator: "|", maxSplits: 1).map(String.init)
        guard parts.count == 2, let seconds = TimeInterval(parts[0]), let size = Int64(parts[1]) else { return nil }
        return OfflineCopyMetadata(dateModified: Date(timeIntervalSince1970: seconds), size: size)
    }

    /// Size of the pinned copy for `path` regardless of freshness, or nil when none is stored.
    static func localFileSize(forPath path: String) -> Int64? {
        guard let url = localURL(forPath: path),
              let size = url.fileByteCount
        else { return nil }
        return size
    }

    /// Prunes the slots no pinned root covers any more (orphans of an unpinned root). A pinned file
    /// the server no longer lists stays until the user removes it.
    static func reconcile() {
        guard let roots = try? storedRoots() else { return }
        pruneListings(roots: roots)
        for entry in slotEntries() where !roots.keeps(entry.path) {
            removeSlot(forPath: entry.path)
        }
    }
}
