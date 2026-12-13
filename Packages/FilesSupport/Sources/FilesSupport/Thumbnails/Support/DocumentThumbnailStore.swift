import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import ShareUploads
#if os(iOS)
    import UIKit
#endif

private enum Constants {
    /// Don't fetch or rasterize page one of PDFs past this size: a huge scanned document
    /// isn't worth the bandwidth or the render cost for a list thumbnail.
    static let maxPDFBytes: Int64 = .init(40 * ByteSize.mebibyte)
    /// Other documents are downloaded whole for Quick Look to draw, so they get a tighter cap.
    static let maxQuickLookBytes: Int64 = .init(10 * ByteSize.mebibyte)
    /// Kinds Quick Look draws beside the Office documents the app opens.
    static let quickLookKinds: Set<String> = ["pages", "numbers", "epub", "usdz", "ttf", "otf"]
    /// Longest side of the render, in pixels. Sized for the biggest grid cell at ~3x, no
    /// more: these are list thumbnails, and every extra pixel is ~4 bytes per image held.
    static let renderPixel: CGFloat = 320
    /// The fetch runs at this priority so it yields to whatever the user is interacting with.
    static let fetchPriority: TaskPriority = .utility
    /// Per key entries kept for the live grid (a `ready` image is ~0.5 MB). Past this the
    /// oldest are dropped; they resolve again fast from `DocumentThumbnailCache`'s disk layer.
    static let retainedKeyCount = 60
}

/// Process wide store of document first page thumbnails, keyed by `DocumentThumbnailCache.cacheKey`.
///
/// Each key gets an `Entry`: a tiny `@Observable` box holding just that key's `State`. A
/// cell observes only its own entry, so one thumbnail resolving redraws one cell, not the
/// whole visible grid.
///
/// The store itself is deliberately NOT `@Observable`: `entry(forKey:)` mutates the backing
/// dictionary, and if that were observed every such call would invalidate every cell.
///
/// `load` runs the fetch + render in a standalone `Task` that a scroll or navigation does
/// not cancel, so revisiting a folder finds the work already done or still progressing.
@MainActor
public final class DocumentThumbnailStore {
    static let shared = DocumentThumbnailStore()

    public enum State {
        /// Being fetched/rendered, not asked for yet, or not downloaded on a metered network (its
        /// next appearance asks again). The cell shows the kind's icon.
        case loading
        case ready(PlatformImage)
        /// Too large, or fetched but nothing could draw it. The cell shows the kind's icon.
        case unavailable

        var isReady: Bool {
            if case .ready = self {
                return true
            }
            return false
        }
    }

    @MainActor
    @Observable
    public final class Entry {
        var state: State = .loading
    }

    private var entries: [String: Entry] = [:]
    private var order: [String] = []
    private var tasks: [String: Task<Void, Never>] = [:]

    init() {}

    /// Whether `item` gets a drawn first page: a PDF, or a document Quick Look can draw, within its
    /// kind's size cap. One rule for every list row and grid tile.
    public nonisolated static func isEligible(_ item: FileItem) -> Bool {
        // A search hit reports no size, so nothing would hold its download to the cap.
        guard item.size > 0, isDocumentKind(item) else {
            return false
        }
        return item.size <= (item.isPDF ? Constants.maxPDFBytes : Constants.maxQuickLookBytes)
    }

    public nonisolated static func isDocumentKind(_ item: FileItem) -> Bool {
        item.isPDF || item.isOfficeDocument || Constants.quickLookKinds.contains(item.kind.lowercased())
    }

    /// Drops every entry and stops every load still running, so no drawn page outlives a session.
    func removeAll() {
        tasks.values.forEach { $0.cancel() }
        tasks.removeAll()
        entries.removeAll()
        order.removeAll()
    }

    func entry(forKey key: String) -> Entry {
        if let existing = entries[key] {
            return existing
        }
        let entry = Entry()
        entries[key] = entry
        order.append(key)
        while order.count > Constants.retainedKeyCount {
            entries.removeValue(forKey: order.removeFirst())
        }
        return entry
    }

    public struct Services: Sendable {
        let serverURL: URL
        let filesClient: FilesClient
        let cache: DocumentThumbnailCache
        let localThumbnails: LocalThumbnailStore
        let offlineFiles: OfflineFileStore
    }

    public struct Conditions: Sendable {
        let now: Date
        var isMetered = false
        var scope = CacheAccountScope.current
    }

    public struct LoadContext: Sendable {
        let key: String
        public let item: FileItem
        let services: Services
        let conditions: Conditions
        let wipeStamp: Int

        var isStale: Bool {
            CacheAccountScope.current != conditions.scope
                || CacheAccountScope.wipeStamp(conditions.scope) != wipeStamp
        }

        func draw(_ fileURL: URL?) async -> PlatformImage? {
            await CacheAccountScope.withPinned(conditions.scope) {
                await services.cache.firstPageImage(key, Constants.renderPixel, fileURL)
            }
        }

        func outcome() async -> State? {
            let seeded = await SeededThumbnail.image(
                from: services.localThumbnails,
                file: .init(path: item.id, size: item.size, modified: item.dateModified),
                maxPixel: Constants.renderPixel, priority: Constants.fetchPriority, now: conditions.now
            )
            if let seeded {
                return .ready(seeded)
            }
            return conditions.isMetered ? await keptOutcome() : await downloadedOutcome()
        }

        private func keptOutcome() async -> State? {
            let offlineFiles = services.offlineFiles
            let item = item
            let kept = await Task.detached(priority: Constants.fetchPriority) { offlineFiles.localURL(item) }.value
            guard !isStale else { return nil }
            if let image = await draw(kept) {
                return .ready(image)
            }
            return kept != nil ? .unavailable : nil
        }

        private func downloadedOutcome() async -> State? {
            guard !isStale else { return nil }
            let filesClient = services.filesClient
            let fetch = item.isPDF ? filesClient.previewFileLowPriority : filesClient.downloadRawFileLowPriority
            guard let fileURL = try? await fetch(services.serverURL, item), !isStale else { return nil }
            return await draw(fileURL).map(State.ready) ?? .unavailable
        }
    }

    @discardableResult
    public func load(
        entry: Entry,
        key: String,
        item: FileItem,
        services: Services,
        conditions: Conditions
    ) -> Task<Void, Never>? {
        switch entry.state {
        case .ready, .unavailable: return nil
        case .loading: break
        }
        guard tasks[key] == nil else { return nil }

        guard Self.isEligible(item) else {
            entry.state = .unavailable
            return nil
        }
        // Read as the load starts: after a wipe or an account switch it neither fetches with the next
        // account's session nor draws into the cache.
        let context = LoadContext(
            key: key,
            item: item,
            services: services,
            conditions: conditions,
            wipeStamp: CacheAccountScope.wipeStamp(conditions.scope)
        )
        let task = Task(priority: Constants.fetchPriority) { [weak self] in
            defer {
                if !Task.isCancelled {
                    self?.tasks[key] = nil
                }
            }
            guard let state = await context.outcome() else { return }
            (self?.entries[key] ?? entry).state = state
        }
        tasks[key] = task
        return task
    }
}
