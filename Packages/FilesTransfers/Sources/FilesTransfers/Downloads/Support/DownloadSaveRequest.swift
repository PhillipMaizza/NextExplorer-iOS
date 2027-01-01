import CoreModels
import FilesClient
import FilesSettings
import FilesSupport
import Foundation
import NetworkClient
import NXTFoundation

/// A download with a chosen place: on the Mac where the user put it in Finder, on iPhone and iPad
/// the Save to Files panel or the share sheet. It runs in the app wide download queue, so it keeps
/// going when the folder it started from closes, can be cancelled, and shows in the activity.
public struct DownloadSaveRequest: Equatable, Sendable {
    public enum Target: Equatable, Sendable {
        #if os(macOS)
            /// The save panel's exact choice; the panel already confirmed replacing anything there.
            case replacing(URL)
            /// A folder picked for several items; each lands under a name nothing there uses yet.
            case into(URL)
        #else
            case device(DeviceSaveDestination)
        #endif
    }

    let item: FileItem
    let target: Target
    let archiveOf: [FileItem]

    public init(item: FileItem, target: Target, archiveOf: [FileItem] = []) {
        self.item = item
        self.target = target
        self.archiveOf = archiveOf
    }
}

#if os(macOS)
    extension MacDownloadSaving {
        /// Puts `source` where `target` says and returns where it landed. A server name is untrusted,
        /// so only its last component is used inside a picked folder.
        private static func place(_ source: URL, for request: DownloadSaveRequest) throws -> URL {
            switch request.target {
            case let .replacing(url):
                try move(source, to: url)
                return url
            case let .into(folder):
                return try move(source, into: folder, fileName: SafeFileName.component(request.item.name))
            }
        }

        private static func move(_ source: URL, into folder: URL, fileName: String) throws -> URL {
            try FileManager.default.placeAtFreeName({ uniqueDestination(in: folder, fileName: fileName) }) {
                try FileManager.default.moveItemWithoutReplacing(at: source, to: $0)
            }
        }

        /// Saves a file, or a whole folder as a real folder tree (no server side zip), and
        /// returns where it landed. Each file streams straight to disk, never through the preview
        /// cache, so a large save neither doubles its disk use nor evicts previews. A folder is
        /// built in a scratch folder and only replaces the destination once every file is down,
        /// so a failed or cancelled save never costs the folder already there.
        static func save(
            _ request: DownloadSaveRequest,
            serverURL: URL,
            filesClient: FilesClient,
            onProgress: @escaping @Sendable (TransferProgress) -> Void
        ) async throws -> URL {
            let item = request.item
            guard request.archiveOf.isEmpty, item.isDirectory else {
                let temporary = try await request.archiveOf.isEmpty
                    ? filesClient.downloadItem(serverURL, item, onProgress)
                    : filesClient.downloadArchive(serverURL, request.archiveOf, item.path, onProgress)
                defer { try? FileManager.default.removeItem(at: temporary) }
                try Task.checkCancellation()
                return try local { try place(temporary, for: request) }
            }
            return try await saveFolder(
                request,
                serverURL: serverURL,
                filesClient: filesClient,
                onProgress: onProgress
            )
        }

        private static func saveFolder(
            _ request: DownloadSaveRequest,
            serverURL: URL,
            filesClient: FilesClient,
            onProgress: @escaping @Sendable (TransferProgress) -> Void
        ) async throws -> URL {
            let item = request.item
            // Strict: a subfolder that can't be listed fails the save instead of leaving it out.
            let files = try await OfflineDownloadsFeature.enumerate(
                roots: [item], serverURL: serverURL, filesClient: filesClient, skipsUnreadableFolders: false
            )
            let totalBytes = files.reduce(Int64(0)) { $0 + max($1.size, 0) }
            let expectedBytes = totalBytes > 0 ? totalBytes : nil
            let fileManager = FileManager.default
            let staging = fileManager.temporaryDirectory
                .appendingPathComponent(
                    NetworkClient.temporaryDownloadName(),
                    isDirectory: true
                )
            defer { try? fileManager.removeItem(at: staging) }
            try local { try fileManager.createDirectory(at: staging, withIntermediateDirectories: true) }
            let rootPrefix = item.id + "/"
            var completedBytes: Int64 = 0
            for file in files {
                try Task.checkCancellation()
                let relativePath = file.id.hasPrefix(rootPrefix)
                    ? String(file.id.dropFirst(rootPrefix.count))
                    : file.name
                // Server names are untrusted: never let one escape the chosen folder.
                guard let target = SafeDestination.within(staging, relativePath) else {
                    throw FilesClientError.decoding(CocoaError(.fileWriteInvalidFileName).localizedDescription)
                }
                let base = completedBytes
                let temporary = try await filesClient.downloadItem(serverURL, file) { update in
                    onProgress(TransferProgress(
                        receivedBytes: base + update.receivedBytes,
                        expectedBytes: expectedBytes
                    ))
                }
                defer { try? fileManager.removeItem(at: temporary) }
                try local { try stage(temporary, at: target) }
                completedBytes += max(file.size, 0)
                onProgress(TransferProgress(receivedBytes: completedBytes, expectedBytes: expectedBytes))
            }
            try Task.checkCancellation()
            return try local { try place(staging, for: request) }
        }

        private static func stage(_ temporary: URL, at target: URL) throws {
            let folder = target.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            _ = try move(temporary, into: folder, fileName: target.lastPathComponent)
        }

        /// A disk failure (full, no permission) reads as a local problem, the way the iOS
        /// Downloads tab reports one, never as a network error.
        private static func local<Value>(_ work: () throws -> Value) throws -> Value {
            do {
                return try work()
            } catch {
                throw FilesClientError.decoding(error.localizedDescription)
            }
        }
    }
#endif
