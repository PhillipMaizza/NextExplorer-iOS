import CoreModels
import Foundation
import NXTFoundation
import Synchronization

public enum CacheAccountScope {
    private struct State {
        var value = ""
        var accountWipes: [String: Int] = [:]
        var everyAccountWipes = 0
    }

    private static let state = Mutex(State())
    @TaskLocal private static var pinnedScope: String?

    /// The scope pinned to the running task by `withPinned`, else the process wide one.
    public static var current: String {
        pinnedScope ?? state.withLock { $0.value }
    }

    /// Synchronous variant of `withPinned`.
    public static func withPinned<T>(_ scope: String, operation: () throws -> T) rethrows -> T {
        try $pinnedScope.withValue(scope, operation: operation)
    }

    /// Runs `operation` (and every child task it starts) under `scope`, so work that began for one
    /// account keeps reading and writing that account's caches after the active account changes.
    public nonisolated(nonsending) static func withPinned<T>(
        _ scope: String, operation: nonisolated(nonsending) () async throws -> T
    ) async rethrows -> T {
        try await $pinnedScope.withValue(scope, operation: operation)
    }

    static func set(_ value: String) {
        state.withLock { $0.value = value }
        guard !value.isEmpty else { return }
        Task.detached(priority: .utility) { OfflineCache.preloadManifest(scope: value) }
    }

    /// Changes whenever `scope`'s caches, or every account's, are wiped. A writer stamps its work when
    /// it starts and drops the write if the stamp moved, so nothing lands after the wipe.
    public static func wipeStamp(_ scope: String) -> Int {
        state.withLock { $0.accountWipes[scope, default: 0] + $0.everyAccountWipes }
    }

    /// Call before wiping one account's caches.
    public static func markWiped(_ scope: String) {
        state.withLock { $0.accountWipes[scope, default: 0] += 1 }
    }

    /// Call before wiping every account's caches.
    static func markEveryAccountWiped() {
        state.withLock { $0.everyAccountWipes += 1 }
    }

    /// Removes one account's preview and raw download slots from `Library/Caches/PreviewCache`.
    public static func clearPreviewCache(scope: String, in cachesDirectory: URL? = nil) {
        FilesService.clearPreviewCache(scope: scope, in: cachesDirectory)
    }

    public static func previewCacheSizeBytes(scope: String, in cachesDirectory: URL? = nil) -> Int64 {
        FilesService.previewCacheSizeBytes(scope: scope, in: cachesDirectory)
    }

    /// Brings `Library/Caches/PreviewCache` back under its byte cap, oldest entries first, for
    /// writers that never trigger the eviction a preview download runs (thumbnails, PDF pages).
    public static func trimPreviewCache() {
        FilesService.evictPreviewCacheIfNeeded()
    }

    static let prefixByteCount = 8
    static let hexDigitsPerByte = 2
    static let prefixSeparator: Character = "-"

    /// The leading part of every file name written for `scope`, for removing just that account's.
    public static func namePrefix(for scope: String) -> String {
        "\(filePrefix(for: scope))\(prefixSeparator)"
    }

    /// `name` carrying the active account's prefix, for cache files that are not keyed by account
    /// themselves (thumbnails), so `clearPreviewCache(scope:)` can remove just that account's.
    public static func scopedFileName(_ name: String, scope: String = CacheAccountScope.current) -> String {
        "\(namePrefix(for: scope))\(name)"
    }

    /// Stable filename prefix for one account's cache files, so a single account's entries can be
    /// removed without touching another's.
    static func filePrefix(for scope: String) -> String {
        scope.sha256Hex(byteCount: prefixByteCount)
    }
}
