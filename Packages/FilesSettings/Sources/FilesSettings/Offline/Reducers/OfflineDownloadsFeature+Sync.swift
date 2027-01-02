import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import Foundation
import Localization
import NetworkClient

extension OfflineDownloadsFeature {
    func syncPinnedRoots(
        state: inout State,
        shouldAnnounceWhenNothingPending: Bool,
        limitedTo rootPaths: Set<String>? = nil,
        newPins: Set<String> = []
    ) -> Effect<Action> {
        let offlineFileStore = offlineFileStore.pinned(to: state.scope)
        let roots = offlineFileStore.pinnedRoots()
        guard !roots.isEmpty else {
            return .run { send in
                offlineFileStore.reconcile()
                if shouldAnnounceWhenNothingPending {
                    await send(.autoSyncFailed)
                }
            }
            .cancellable(id: CancelID(scope: state.scope), cancelInFlight: true)
        }
        let walkedRoots = rootPaths.map { paths in roots.filter { paths.contains($0.path) } } ?? roots
        let isFullSync = rootPaths == nil
        let rootItems = walkedRoots.map { Self.fileItem(from: $0.isDirectory ? $0 : $0.parentFolder) }
        let serverURL = state.serverURL
        let scope = state.scope
        let filesClient = filesClient
        let deviceStorage = deviceStorage
        let now = date.now
        let job = SyncJob(
            rootItems: rootItems,
            roots: roots,
            isFullSync: isFullSync,
            shouldAnnounceWhenNothingPending: shouldAnnounceWhenNothingPending,
            serverURL: serverURL,
            filesClient: filesClient,
            deviceStorage: deviceStorage,
            now: now,
            offlineFileStore: offlineFileStore,
            newPins: newPins
        )
        return .run { send in
            try await CacheAccountScope.withPinned(scope) {
                try await job.run(send: send)
            }
        } catch: { error, send in
            guard !(error is CancellationError) else { return }
            await send(.autoSyncFailed)
        }
        .cancellable(id: CancelID(scope: state.scope), cancelInFlight: true)
    }

    struct SyncJob: Sendable {
        let rootItems: [FileItem]
        let roots: [OfflinePinnedRoot]
        let isFullSync: Bool
        let shouldAnnounceWhenNothingPending: Bool
        let serverURL: URL
        let filesClient: FilesClient
        let deviceStorage: DeviceStorageClient
        let now: Date
        let offlineFileStore: OfflineFileStore
        let newPins: Set<String>

        func run(send: Send<Action>) async throws {
            let walk = try await OfflineDownloadsFeature.walk(
                roots: rootItems,
                serverURL: serverURL,
                filesClient: filesClient,
                keeps: { roots.keeps($0) },
                onListing: saveKeptListing
            )
            if isFullSync, !walk.hasIncompleteWalk {
                offlineFileStore.setLastAutoSyncAt(now)
            }
            let files = walk.files
            offlineFileStore.reconcile()
            let pending = files.filter { offlineFileStore.localURL($0) == nil }
            guard !pending.isEmpty else {
                await reportNothingPending(walk, send: send)
                return
            }
            if Task.isCancelled {
                return
            }
            guard OfflineDownloadsFeature.fits(pending, freeBytes: deviceStorage.freeBytes()) else {
                await send(.insufficientSpace(newPins: newPins))
                return
            }
            let areAllSaved = await download(pending, send: send)
            offlineFileStore.reconcile()
            if Task.isCancelled {
                return
            }
            guard areAllSaved else {
                await send(.failed(L10n.Offline.downloadFailed))
                return
            }
            await send(
                walk
                    .hasForbiddenFolders && shouldAnnounceWhenNothingPending
                    ? .failed(OfflineDownloadsFeature.forbiddenMessage)
                    : .completed
            )
        }

        @Sendable
        private func saveKeptListing(path: String, listing: BrowseResult) {
            guard roots.keeps(path) else { return }
            OfflineDownloadsFeature.listingSink(offlineFileStore, fetchedAt: now)(path, listing)
        }

        private func download(_ pending: [FileItem], send: Send<Action>) async -> Bool {
            await send(.prepared(fileCount: pending.count))
            offlineFileStore.setInterrupted(true)
            return await BackgroundActivity.run(name: OfflineDownloadsFeature.Constants.syncTaskName) {
                await OfflineDownloadsFeature.runDownloads(
                    pending,
                    serverURL: serverURL,
                    filesClient: filesClient,
                    send: send
                )
            }
        }

        private func reportNothingPending(_ walk: OfflineWalkResult, send: Send<Action>) async {
            if walk.hasIncompleteWalk {
                if shouldAnnounceWhenNothingPending {
                    await send(.waitingForNetwork)
                } else {
                    await send(.autoSyncFailed)
                }
            } else if walk.hasForbiddenFolders {
                await send(
                    shouldAnnounceWhenNothingPending
                        ? .failed(OfflineDownloadsFeature.forbiddenMessage)
                        : .autoSyncFailed
                )
            } else if shouldAnnounceWhenNothingPending {
                await send(.prepared(fileCount: 0))
                await send(.completed)
            }
        }
    }

    static var forbiddenMessage: String {
        FilesClientError.forbidden(message: nil).userMessage
    }

    public static func fileItem(from root: OfflinePinnedRoot) -> FileItem {
        FileItem(
            name: (root.path as NSString).lastPathComponent,
            path: (root.path as NSString).deletingLastPathComponent,
            dateModified: FileItem.unknownDate,
            size: 0,
            kind: root.isDirectory ? FileItem.directoryKind : (root.path as NSString).pathExtension
        )
    }

    static func mergedRoots(existing: [OfflinePinnedRoot], adding: [OfflinePinnedRoot]) -> [OfflinePinnedRoot] {
        var merged = existing
        for root in adding {
            if let index = merged.firstIndex(where: { $0.path == root.path }) {
                merged[index] = root
            } else {
                merged.append(root)
            }
        }
        return merged
    }

    static func downloadOne(
        _ file: FileItem,
        key: Int,
        counter: DownloadProgressCounter,
        continuation: AsyncStream<Action>.Continuation,
        fetch: @Sendable (@escaping @Sendable (Double) -> Void) async -> URL?
    ) async {
        if Task.isCancelled {
            return
        }
        continuation.yield(.willDownload(name: file.name))
        let url = await fetch { fraction in
            if let snapshot = counter.progress(key: key, fileFraction: fraction) {
                continuation.yield(.progressed(filesDone: snapshot.filesDone, unitsDone: snapshot.unitsDone))
            }
        }
        let snapshot = counter.complete(key: key, success: url != nil)
        continuation.yield(.progressed(filesDone: snapshot.filesDone, unitsDone: snapshot.unitsDone))
    }

    static func runDownloads(
        _ files: [FileItem], serverURL: URL, filesClient: FilesClient, send: Send<Action>
    ) async -> Bool {
        await filesClient.flushDownloadConnections()
        let counter = DownloadProgressCounter()
        let (events, continuation) = AsyncStream<Action>.makeStream()
        await withTaskGroup(of: Void.self) { outer in
            outer.addTask {
                for await action in events {
                    await send(action)
                }
            }
            outer.addTask {
                await withTaskGroup(of: Void.self) { group in
                    var iterator = files.makeIterator()
                    var nextKey = 0
                    func addNext() -> Bool {
                        guard let file = iterator.next() else { return false }
                        let key = nextKey
                        nextKey += 1
                        group.addTask {
                            await downloadOne(file, key: key, counter: counter, continuation: continuation) {
                                try? await filesClient.offlineDownloadFile(serverURL, file, $0)
                            }
                        }
                        return true
                    }
                    for _ in 0 ..< Constants.maxConcurrentDownloads where addNext() {}
                    while await group.next() != nil {
                        if Task.isCancelled {
                            break
                        }
                        _ = addNext()
                    }
                }
                continuation.finish()
            }
        }
        return counter.savedFiles == files.count
    }

    static func listingSink(
        _ store: OfflineFileStore, fetchedAt: Date
    ) -> @Sendable (String, BrowseResult) -> Void {
        { path, result in
            store.saveListing(CachedDirectory(
                path: path,
                items: result.items,
                access: result.access,
                fetchedAt: fetchedAt
            ))
        }
    }

    static func downloadableListing(
        _ path: String, serverURL: URL, filesClient: FilesClient
    ) async throws -> BrowseResult {
        let result = try await apiResult { try await filesClient.browse(serverURL, path) }.get()
        guard result.access.canDownload else { throw FilesClientError.forbidden(message: nil) }
        return result
    }

    public static func enumerate(
        roots: [FileItem], serverURL: URL, filesClient: FilesClient, skipsUnreadableFolders: Bool = true
    ) async throws -> [FileItem] {
        try await walk(
            roots: roots, serverURL: serverURL, filesClient: filesClient, skipsUnreadableFolders: skipsUnreadableFolders
        ).files
    }

    struct WalkSeed {
        var files: [FileItem]
        var queue: [FileItem]
        var seen: Set<String>

        mutating func absorb(_ items: [FileItem], under folder: String, keeps: (String) -> Bool) {
            let isInFolder = { (path: String) in folder.isEmpty || path.hasPrefix(folder + "/") }
            for item in items where isInFolder(item.id) && keeps(item.id) && seen.insert(item.id).inserted {
                if item.isDirectory {
                    queue.append(item)
                } else {
                    files.append(item)
                }
            }
        }
    }

    static func seedWalk(_ roots: [FileItem]) -> WalkSeed {
        var files: [FileItem] = []
        var queue: [FileItem] = []
        var seen = Set<String>()
        for item in roots where seen.insert(item.id).inserted {
            if item.isDirectory {
                queue.append(item)
            } else {
                files.append(item)
            }
        }
        return WalkSeed(files: files, queue: queue, seen: seen)
    }

    static func listFolder(
        _ dir: FileItem,
        serverURL: URL,
        filesClient: FilesClient,
        skipsUnreadableFolders: Bool,
        onListing: (@Sendable (String, BrowseResult) -> Void)?
    ) async throws -> (folder: String, outcome: FolderOutcome) {
        do {
            let result = try await downloadableListing(dir.id, serverURL: serverURL, filesClient: filesClient)
            onListing?(dir.id, result)
            return (dir.id, .items(result.items))
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            guard skipsUnreadableFolders else { throw error }
            return (dir.id, FolderOutcome(failure: error))
        }
    }

    static func walk(
        roots: [FileItem],
        serverURL: URL,
        filesClient: FilesClient,
        skipsUnreadableFolders: Bool = true,
        keeps: @Sendable (String) -> Bool = { _ in true },
        onListing: (@Sendable (String, BrowseResult) -> Void)? = nil
    ) async throws -> OfflineWalkResult {
        var failedFolders: [String] = []
        var forbiddenFolders: [String] = []
        var frontier = seedWalk(roots)
        guard !frontier.queue.isEmpty else { return OfflineWalkResult(files: frontier.files) }
        try await withThrowingTaskGroup(of: (folder: String, outcome: FolderOutcome).self) { group in
            var active = 0
            func fill() {
                while active < Constants.maxConcurrentBrowses, let dir = frontier.queue.popLast() {
                    group.addTask {
                        try await listFolder(
                            dir,
                            serverURL: serverURL,
                            filesClient: filesClient,
                            skipsUnreadableFolders: skipsUnreadableFolders,
                            onListing: onListing
                        )
                    }
                    active += 1
                }
            }
            fill()
            while let (folder, outcome) = try await group.next() {
                active -= 1
                try Task.checkCancellation()
                var items: [FileItem] = []
                switch outcome {
                case let .items(listed): items = listed
                case .gone: break
                case .forbidden: forbiddenFolders.append(folder)
                case .failed: failedFolders.append(folder)
                }
                frontier.absorb(items, under: folder, keeps: keeps)
                fill()
            }
        }
        return OfflineWalkResult(
            files: frontier.files, failedFolders: failedFolders, forbiddenFolders: forbiddenFolders
        )
    }

    enum FolderOutcome: Sendable {
        case items([FileItem])
        case gone
        case forbidden
        case failed

        init(failure error: any Error) {
            switch error as? FilesClientError {
            case .server(statusCode: HTTPStatus.notFound.rawValue),
                 .serverMessage(statusCode: HTTPStatus.notFound.rawValue, _):
                self = .gone
            case .forbidden:
                self = .forbidden
            default:
                self = .failed
            }
        }
    }
}

private extension OfflinePinnedRoot {
    var parentFolder: OfflinePinnedRoot {
        OfflinePinnedRoot(path: (path as NSString).deletingLastPathComponent, isDirectory: true)
    }
}
