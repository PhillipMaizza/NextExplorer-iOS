import CoreModels
import Foundation
import NXTFoundation

private struct EvictionSlot {
    let url: URL
    let modified: Date
    let size: Int64
}

extension FilesService {
    private static let evictionLock = NSLock()

    /// Evicts the least recently modified cache slots once the preview/download/thumbnail cache
    /// exceeds `previewCacheMaxBytes`. Runs after each successful download (already an I/O heavy
    /// op) so growth stays bounded within a single long session, not just across relaunches. A
    /// whole item slot (its file and `.meta`, or a single thumbnail file) is removed at once so a
    /// slot is never left half evicted.
    /// `protecting` is the slot the caller just wrote: it is about to be handed back, so it is
    /// never a candidate even when it alone is larger than the budget. `cachesRoot` is a seam for
    /// tests; production uses the app's Caches directory.
    static func evictPreviewCacheIfNeeded(protecting protectedSlot: URL? = nil, in cachesRoot: URL? = nil) {
        evictionLock.lock()
        defer { evictionLock.unlock() }

        let fileManager = FileManager.default
        guard let cachesDirectory = cachesRoot ?? (try? fileManager.url(
            for: .cachesDirectory, in: .userDomainMask, appropriateFor: nil, create: false
        )) else { return }
        let root = cachesDirectory.appendingPathComponent(Self.previewCacheRootDirectory, isDirectory: true)

        var slots: [EvictionSlot] = []
        for namespace in [Self.previewCacheNamespace, Self.rawDownloadCacheNamespace] {
            slots += itemSlots(in: root.appendingPathComponent(namespace, isDirectory: true))
        }
        // Thumbnails, remembered thumbnail URLs and rendered PDF pages are flat files (not per
        // item directories), so each file is its own slot. Without this they escaped eviction
        // entirely and grew the cache without bound.
        for flatDirectory in Self.flatScopedCacheSubdirectories {
            slots += fileSlots(in: root.appendingPathComponent(flatDirectory, isDirectory: true))
        }

        var total = slots.reduce(0) { $0 + $1.size }
        let protectedPath = protectedSlot?.standardizedFileURL.path
        for slot in slots.sorted(by: { $0.modified < $1.modified }) {
            guard total > Self.previewCacheMaxBytes else { break }
            if slot.url.standardizedFileURL.path == protectedPath {
                continue
            }
            try? fileManager.removeItem(at: slot.url)
            total -= slot.size
        }
    }

    private static let evictionKeys: [URLResourceKey] = [.fileSizeKey, .contentModificationDateKey]

    private static func itemSlots(in namespaceRoot: URL) -> [EvictionSlot] {
        let fileManager = FileManager.default
        let slotDirectories = (try? fileManager.contentsOfDirectory(
            at: namespaceRoot, includingPropertiesForKeys: [.contentModificationDateKey], options: []
        )) ?? []
        return slotDirectories.map { slotDirectory in
            let contents = (try? fileManager.contentsOfDirectory(
                at: slotDirectory, includingPropertiesForKeys: evictionKeys, options: []
            )) ?? []
            let entries = contents.map(evictionSlot(for:))
            return EvictionSlot(
                url: slotDirectory,
                modified: entries.map(\.modified).max() ?? .distantPast,
                size: entries.reduce(0) { $0 + $1.size }
            )
        }
    }

    private static func fileSlots(in flatRoot: URL) -> [EvictionSlot] {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: flatRoot, includingPropertiesForKeys: evictionKeys, options: []
        )) ?? []
        return files.map(evictionSlot(for:))
    }

    private static func evictionSlot(for file: URL) -> EvictionSlot {
        let values = try? file.resourceValues(forKeys: Set(evictionKeys))
        return EvictionSlot(
            url: file, modified: values?.contentModificationDate ?? .distantPast, size: Int64(values?.fileSize ?? 0)
        )
    }

    /// One subdirectory per item path, keyed by a SHA256 of the full `item.id`. A hash is
    /// injective in a way slash flattening was not (`a/b` and `a_b` both flattened to `a_b`
    /// and could serve each other's bytes on a matching size/mtime) and can never traverse.
    static func previewCacheDirectory(
        for item: FileItem, namespace: String, scope: String = CacheAccountScope.current, in cachesRoot: URL? = nil
    ) -> URL {
        let cachesDirectory = cachesRoot
            ?? (try? FileManager.default.url(
                for: .cachesDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            ))
            ?? FileManager.default.temporaryDirectory
        // The account is folded into the slot key so two accounts never serve each other's
        // downloaded preview/raw bytes for a matching item id.
        let key = CacheLayout.key(scope, item.id).sha256Hex()
        return cachesDirectory.appendingPathComponent(Self.previewCacheRootDirectory, isDirectory: true)
            .appendingPathComponent(namespace, isDirectory: true)
            .appendingPathComponent(CacheAccountScope.scopedFileName(key, scope: scope), isDirectory: true)
    }

    private static func previewCacheEntries(scope: String, in cachesDirectory: URL?) -> [URL] {
        let fileManager = FileManager.default
        guard let cachesDirectory = cachesDirectory ?? (try? fileManager.url(
            for: .cachesDirectory, in: .userDomainMask, appropriateFor: nil, create: false
        )) else { return [] }
        let root = cachesDirectory.appendingPathComponent(previewCacheRootDirectory, isDirectory: true)
        let prefix = CacheAccountScope.namePrefix(for: scope)
        let names = [previewCacheNamespace, rawDownloadCacheNamespace, CacheLayout.openWithDirectoryName]
            + flatScopedCacheSubdirectories
        return names.flatMap { name in
            let directory = root.appendingPathComponent(name, isDirectory: true)
            let entries = (try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
            return entries.filter { $0.lastPathComponent.hasPrefix(prefix) }
        }
    }

    /// Removes one account's downloaded preview and raw bytes and thumbnails, leaving other accounts'.
    static func clearPreviewCache(scope: String, in cachesDirectory: URL? = nil) {
        evictionLock.lock()
        defer { evictionLock.unlock() }
        for entry in previewCacheEntries(scope: scope, in: cachesDirectory) {
            try? FileManager.default.removeItem(at: entry)
        }
    }

    static func previewCacheSizeBytes(scope: String, in cachesDirectory: URL? = nil) -> Int64 {
        let keys: [URLResourceKey] = [.fileSizeKey, .isRegularFileKey]
        var total: Int64 = 0
        for entry in previewCacheEntries(scope: scope, in: cachesDirectory) {
            let nested = FileManager.default.enumerator(at: entry, includingPropertiesForKeys: keys)?
                .compactMap { $0 as? URL } ?? []
            for url in [entry] + nested {
                let values = try? url.resourceValues(forKeys: Set(keys))
                if values?.isRegularFile == true {
                    total += Int64(values?.fileSize ?? 0)
                }
            }
        }
        return total
    }
}
