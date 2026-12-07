import ComposableArchitecture
import CoreModels
import FilesClient
import FolderPickerFeature
import Foundation
import Localization
import NetworkClient

extension DownloadQueueFeature {
    func download(_ job: DownloadJob, serverURL: URL, scope: String) -> Effect<Action> {
        let filesClient = filesClient
        let localDownloadStore = localDownloadStore
        let deviceSaver = deviceSaver
        let keptCopies = offlineFileStore.pinned(to: cacheScopeSource.current())
        let tools = TransferTools(
            filesClient: filesClient,
            localDownloadStore: localDownloadStore,
            deviceSaver: deviceSaver,
            fetch: Self.fetcher(for: job, serverURL: serverURL, filesClient: filesClient, keptCopies: keptCopies)
        )
        return .run { send in await BackgroundActivity.whileTransferring(name: Self.activityName) {
            let result = await Self.transferReportingProgress(
                job,
                serverURL: serverURL,
                scope: scope,
                tools: tools,
                send: send
            )
            guard let result, !Task.isCancelled else {
                #if os(iOS)
                    if case let .success(url)? = result, job.deviceDestination.shouldKeepStagedCopy {
                        deviceSaver.discard([url])
                    }
                #endif
                return
            }
            await send(.downloadResponse(id: job.id, result))
        } }
        .cancellable(id: CancelID.job(job.id))
        .cancellable(id: CancelID.transfers)
    }

    static func transferReportingProgress(
        _ job: DownloadJob,
        serverURL: URL,
        scope: String,
        tools: TransferTools,
        send: Send<Action>
    ) async -> Result<URL, FilesClientError>? {
        let (progress, continuation) = AsyncStream<TransferProgress>
            .makeStream(bufferingPolicy: .bufferingNewest(1))

        return await withTaskGroup(
            of: Void.self, returning: Result<URL, FilesClientError>?.self
        ) { group in
            group.addTask {
                for await update in progress {
                    await send(.progress(id: job.id, update))
                }
            }
            let result: Result<URL, FilesClientError>?
            do {
                result = try await apiResult {
                    try await Self.transferOne(job, serverURL: serverURL, scope: scope, tools: tools) { update in
                        continuation.yield(update)
                    }
                }
            } catch {
                result = nil
            }
            continuation.finish()
            await group.waitForAll()
            return result
        }
    }

    struct TransferTools: Sendable {
        let filesClient: FilesClient
        let localDownloadStore: LegacyDownloadStore
        let deviceSaver: DeviceSaver
        let fetch: @Sendable (FileItem, @escaping @Sendable (TransferProgress) -> Void) async throws -> URL
    }

    static func fetcher(
        for job: DownloadJob,
        serverURL: URL,
        filesClient: FilesClient,
        keptCopies: OfflineFileStore
    ) -> @Sendable (FileItem, @escaping @Sendable (TransferProgress) -> Void) async throws -> URL {
        { item, onProgress in
            if !job.archiveOf.isEmpty {
                return try await filesClient.downloadArchive(serverURL, job.archiveOf, item.path, onProgress)
            }
            if let kept = keptCopies.localURL(item), let copy = Self.temporaryCopy(of: kept) {
                return copy
            }
            return try await filesClient.downloadItem(serverURL, item, onProgress)
        }
    }

    static func transferOne(
        _ job: DownloadJob,
        serverURL: URL,
        scope: String,
        tools: TransferTools,
        onProgress: @escaping @Sendable (TransferProgress) -> Void
    ) async throws -> URL {
        await tools.filesClient.flushDownloadConnections()
        #if os(macOS)
            if let target = job.saveTarget {
                return try await MacDownloadSaving.save(
                    DownloadSaveRequest(item: job.item, target: target, archiveOf: job.archiveOf),
                    serverURL: serverURL,
                    filesClient: tools.filesClient
                ) { update in
                    onProgress(update)
                }
            }
        #endif
        #if os(macOS)
            let temporaryURL = try await tools.fetch(job.item) { update in
                onProgress(update)
            }
            defer { try? FileManager.default.removeItem(at: temporaryURL) }
            try Task.checkCancellation()
            do {
                return try tools.localDownloadStore.save(temporaryURL, job.fileName, scope)
            } catch {
                throw FilesClientError.decoding(error.localizedDescription)
            }
        #else
            return try await Self.saveToDevice(job, fetch: tools.fetch, deviceSaver: tools.deviceSaver) { update in
                onProgress(update)
            }
        #endif
    }

    static let activityName = "NextExplorer download"

    #if os(iOS)
        private static func saveToDevice(
            _ job: DownloadJob,
            fetch: @Sendable (FileItem, @escaping @Sendable (TransferProgress) -> Void) async throws -> URL,
            deviceSaver: DeviceSaver,
            onProgress: @escaping @Sendable (TransferProgress) -> Void
        ) async throws -> URL {
            let temporaryURL = try await fetch(job.item, onProgress)
            guard !Task.isCancelled else {
                try? FileManager.default.removeItem(at: temporaryURL)
                throw CancellationError()
            }
            let staged: URL
            do {
                staged = try deviceSaver.stage(temporaryURL, job.fileName)
            } catch {
                try? FileManager.default.removeItem(at: temporaryURL)
                throw FilesClientError.decoding(error.localizedDescription)
            }
            guard case let .photos(isVideo) = job.deviceDestination else {
                return staged
            }
            defer { deviceSaver.discard([staged]) }
            do {
                try await deviceSaver.saveToPhotos(staged, isVideo)
            } catch DeviceSaveError.photosAccessDenied {
                throw FilesClientError.serverMessage(statusCode: 0, message: L10n.DownloadQueue.photosAccessDenied)
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                throw FilesClientError.serverMessage(statusCode: 0, message: L10n.DownloadQueue.photosSaveFailed)
            }
            return staged
        }
    #endif

    static func temporaryCopy(of kept: URL) -> URL? {
        let copy = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(NetworkClient.downloadTemporaryFilePrefix)\(UUID().uuidString)")
            .appendingPathExtension(kept.pathExtension)
        do {
            try FileManager.default.copyItem(at: kept, to: copy)
            return copy
        } catch {
            return nil
        }
    }

    func discardStaged(_ jobs: [DownloadJob]) {
        #if os(iOS)
            let staged = jobs.compactMap { $0.deviceDestination.shouldKeepStagedCopy ? $0.savedURL : nil }
            if !staged.isEmpty {
                deviceSaver.discard(staged)
            }
        #endif
    }

    static func message(for error: FilesClientError) -> String {
        switch error {
        case let .serverMessage(_, message): message
        default: error.userMessage
        }
    }
}
