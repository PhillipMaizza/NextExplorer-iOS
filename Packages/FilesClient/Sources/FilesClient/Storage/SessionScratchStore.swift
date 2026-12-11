import Dependencies
import DependenciesMacros
import Foundation
import NetworkClient

/// The app's scratch files in `tmp`: archive entries extracted for preview, rendered HTML and
/// Markdown previews, files staged for upload, files staged for Save to Files, files dropped on a window, upload
/// envelopes, and download bodies a
/// caller never
/// moved (a crash mid transfer). Each owner cleans up after itself, but a kill or a crash leaves
/// them behind, and they hold one account's file contents. Purged at every session boundary with
/// the cache stores, so nothing survives into the next sign in. The shared HTTP cache goes too:
/// the app's sessions keep none, but an install from before that may still hold responses there.
@DependencyClient
public struct SessionScratchStore: Sendable {
    public enum Scope: Equatable, Sendable {
        /// Sign out and session expiry: every upload is torn down with the session.
        case everything
        /// A fresh sign in: the new session is already mounting, so it may be staging and uploading
        /// files shared into the app while signed out, or streaming its first thumbnails to
        /// temporary download files. Those stay; the sign out before it emptied them anyway.
        case keepingActiveTransfers
    }

    public var purge: @Sendable (_ scope: Scope) -> Void
    public var remove: @Sendable (_ url: URL) -> Void
    public var copy: @Sendable (_ url: URL) -> URL?
    public var prepare: @Sendable (_ destination: URL) -> Void
    public var move: @Sendable (_ source: URL, _ destination: URL) throws -> Void
}

public enum SessionScratchLocation {
    public static let archiveBrowser = "ArchiveBrowser"
    public static let htmlPreview = "HTMLPreview"
    public static let pendingUploads = "PendingUploads"
    public static let droppedFiles = "DroppedFiles"
    public static let deviceSaveStaging = "DeviceSaveStaging"
    public static let uploadEnvelopePrefix = "upload-"
}

public extension SessionScratchStore {
    static func live(temporaryDirectory: URL = FileManager.default.temporaryDirectory) -> SessionScratchStore {
        SessionScratchStore(purge: { scope in
            let fileManager = FileManager.default
            var folders = [
                SessionScratchLocation.archiveBrowser, SessionScratchLocation.htmlPreview,
                SessionScratchLocation.droppedFiles,
            ]
            if scope == .everything {
                folders.append(SessionScratchLocation.pendingUploads)
                folders.append(SessionScratchLocation.deviceSaveStaging)
            }
            for name in folders {
                try? fileManager.removeItem(at: temporaryDirectory.appendingPathComponent(name, isDirectory: true))
            }
            // Upload envelopes and download bodies may belong to the session that is starting.
            let prefixes = scope == .everything
                ? [SessionScratchLocation.uploadEnvelopePrefix, NetworkClient.downloadTemporaryFilePrefix]
                : []
            let entries = (try? fileManager.contentsOfDirectory(
                at: temporaryDirectory,
                includingPropertiesForKeys: nil
            )) ?? []
            for entry in entries where prefixes.contains(where: entry.lastPathComponent.hasPrefix) {
                try? fileManager.removeItem(at: entry)
            }
            URLCache.shared.removeAllCachedResponses()
        }, remove: { try? FileManager.default.removeItem(at: $0) }, copy: { kept in
            let copy = temporaryDirectory
                .appendingPathComponent(NetworkClient.temporaryDownloadName())
                .appendingPathExtension(kept.pathExtension)
            do {
                try FileManager.default.copyItem(at: kept, to: copy)
                return copy
            } catch {
                return nil
            }
        }, prepare: prepareDestination, move: moveFile)
    }

    private static func prepareDestination(_ destination: URL) {
        let fileManager = FileManager.default
        try? fileManager.createDirectory(
            at: destination.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? fileManager.removeItem(at: destination)
    }

    private static func moveFile(_ source: URL, to destination: URL) throws {
        let fileManager = FileManager.default
        try fileManager.createDirectory(
            at: destination.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? fileManager.removeItem(at: destination)
        try fileManager.moveItem(at: source, to: destination)
    }
}

extension SessionScratchStore: DependencyKey {
    public static let liveValue: SessionScratchStore = .live()
    public static let testValue = SessionScratchStore(
        purge: { _ in }, remove: { _ in }, copy: { _ in nil }, prepare: { _ in }, move: { _, _ in }
    )
    public static let previewValue = SessionScratchStore(
        purge: { _ in }, remove: { _ in }, copy: { _ in nil }, prepare: { _ in }, move: { _, _ in }
    )
}

public extension DependencyValues {
    var sessionScratchStore: SessionScratchStore {
        get { self[SessionScratchStore.self] }
        set { self[SessionScratchStore.self] = newValue }
    }
}
