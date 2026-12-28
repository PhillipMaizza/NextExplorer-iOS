import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import NXTFoundation
import SwiftUI
import UniformTypeIdentifiers

private enum DragConstants {
    static let itemTypeIdentifier = "\(AppIdentity.bundleIdentifier).item"
    static let pathSeparator = "/"
    static let currentDirectorySegment = "."
    static let parentDirectorySegment = ".."
    static let nulScalar: Unicode.Scalar = "\0"
}

extension UTType {
    /// In app drag payload: which server item is being dragged. Declared in the app's
    /// Info.plist so it never leaves the process as anything the system would try to keep.
    static let nextExplorerItem = UTType(exportedAs: DragConstants.itemTypeIdentifier)
}

/// Which server and account a drag started in. A drop only moves rows when it names the account
/// the receiving window is showing, so a same path row of another server or account is never moved.
public struct DragOrigin: Codable, Equatable, Sendable {
    let serverURL: String
    let scope: String

    public static func current(serverURL: URL, scope: String) -> DragOrigin {
        DragOrigin(serverURL: serverURL.absoluteString, scope: scope)
    }
}

public struct ServerItemReference: Codable, Transferable {
    public let id: String
    /// Absent in a payload written before drags carried an identity, which a drop refuses.
    public var origin: DragOrigin?
    /// The dragged row itself, so another Browse window, which does not list it, can move it.
    public var item: FileItem?
    /// Every selected row when the dragged one is part of a multi selection.
    var batch: [FileItem]?

    public static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .nextExplorerItem)
    }

    /// A drag of `item`: the whole selection travels along when the row is part of it.
    init(dragging item: FileItem, selection: [FileItem] = [], origin: DragOrigin? = nil) {
        id = item.id
        self.origin = origin
        self.item = item
        batch = selection.count > 1 && selection.contains { $0.id == item.id } ? selection : nil
    }

    public init(id: String, item: FileItem? = nil, batch: [FileItem]? = nil, origin: DragOrigin? = nil) {
        self.id = id
        self.origin = origin
        self.item = item
        self.batch = batch
    }

    /// The rows this drag carries, without duplicates.
    public var items: [FileItem] {
        let carried = batch ?? item.map { [$0] } ?? []
        var seen: Set<FileItem.ID> = []
        return carried.filter { seen.insert($0.id).inserted }
    }
}

/// Any app can export the drag type, so a payload's rows are checked before they are moved. A
/// well formed row of this server is a relative path with a plain name: no empty, `.` or `..`
/// segments (which would reach outside the listing), no leading separator and no NUL.
public enum DropPathValidation {
    public static func isSafe(_ item: FileItem) -> Bool {
        isSafeName(item.name) && (item.path.isEmpty || isSafeRelativePath(item.path))
    }

    static func isSafeRelativePath(_ path: String) -> Bool {
        guard !path.isEmpty, !path.unicodeScalars.contains(DragConstants.nulScalar) else { return false }
        return path.split(separator: Character(DragConstants.pathSeparator), omittingEmptySubsequences: false)
            .allSatisfy {
                !$0.isEmpty && $0 != DragConstants.currentDirectorySegment && $0 != DragConstants.parentDirectorySegment
            }
    }

    private static func isSafeName(_ name: String) -> Bool {
        !name.isEmpty
            && name != DragConstants.currentDirectorySegment
            && name != DragConstants.parentDirectorySegment
            && !name.contains(DragConstants.pathSeparator)
            && !name.unicodeScalars.contains(DragConstants.nulScalar)
    }
}

/// A dragged row. Inside the app it is a reference (drop on a folder to move it); dragged out
/// a file becomes a file promise: the download only starts once the drop lands, and the copy
/// keeps its real name. Folders never export as a file.
public struct DraggedServerItem: Transferable {
    public let reference: ServerItemReference
    let fileName: String
    let isDirectory: Bool
    let canExport: Bool
    let fetch: @Sendable () async throws -> URL

    public static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation(exporting: \.reference)
        FileRepresentation(exportedContentType: .data) { item in
            try await SentTransferredFile(item.fetch())
        }
        .exportingCondition { !$0.isDirectory && $0.canExport }
        .suggestedFileName { $0.fileName }
    }
}

public extension DraggedServerItem {
    init(
        item: FileItem,
        selection: [FileItem] = [],
        serverURL: URL,
        scope: String,
        canExport: Bool = true
    ) {
        @Dependency(\.filesClient) var filesClient
        self.init(
            reference: ServerItemReference(
                dragging: item,
                selection: selection,
                origin: .current(serverURL: serverURL, scope: scope)
            ),
            fileName: item.name,
            isDirectory: item.isDirectory,
            canExport: canExport
        ) {
            try await filesClient.downloadRawFile(serverURL, item)
        }
    }
}

/// Builds a row's drag payload only when asked. `draggable` takes its payload as an escaping
/// autoclosure, and building one walks the selection, so a row must not build it while it renders.
public struct DraggedServerItemBuilder {
    let item: FileItem
    let serverURL: URL
    let scope: String
    let selection: () -> [FileItem]

    public init(item: FileItem, serverURL: URL, scope: String, selection: @escaping () -> [FileItem]) {
        self.item = item
        self.serverURL = serverURL
        self.scope = scope
        self.selection = selection
    }

    public func build() -> DraggedServerItem {
        DraggedServerItem(
            item: item,
            selection: selection(),
            serverURL: serverURL,
            scope: scope
        )
    }
}

/// What a list row, grid cell or the folder background takes on a touch device: rows of this
/// app (moved) or files from the Files app and Photos (uploaded).
public enum BrowseDrop: Transferable {
    case items([FileItem], origin: DragOrigin?)
    case file(URL)

    public static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation(importing: { (reference: ServerItemReference) in
            BrowseDrop.items(reference.items, origin: reference.origin)
        })
        FileRepresentation(importedContentType: .item) { received in
            try BrowseDrop.file(DroppedFileStaging.stage(received.file, isOriginal: received.isOriginalFile))
        }
    }
}

public enum DroppedFileStaging {
    static let directoryName = SessionScratchLocation.droppedFiles
    private static let pathSeparator = DragConstants.pathSeparator

    static func directory(in temporaryDirectory: URL = FileManager.default.temporaryDirectory) -> URL {
        temporaryDirectory.appendingPathComponent(directoryName, isDirectory: true)
    }

    static func copy(_ source: URL, fileManager: FileManager = .default) throws -> URL {
        try stage(source, isOriginal: true, fileManager: fileManager)
    }

    static func stage(_ source: URL, isOriginal: Bool, fileManager: FileManager = .default) throws -> URL {
        let didAccess = source.startAccessingSecurityScopedResource()
        defer {
            if didAccess {
                source.stopAccessingSecurityScopedResource()
            }
        }
        _ = UploadStagingLocation.firstUsedAt
        let directory = directory(in: fileManager.temporaryDirectory)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let destination = directory.appendingPathComponent(source.lastPathComponent)
        do {
            if isOriginal {
                try fileManager.copyItem(at: source, to: destination)
            } else {
                try fileManager.moveItem(at: source, to: destination)
            }
        } catch {
            try? fileManager.removeItem(at: directory)
            throw error
        }
        return destination
    }

    /// Deletes the drop copy at `url` with its folder. Anything outside the drop directory is left alone.
    public static func discardCopy(at url: URL, temporaryDirectory: URL = FileManager.default.temporaryDirectory) {
        let root = directory(in: temporaryDirectory).standardizedFileURL.path
        let folder = url.deletingLastPathComponent().standardizedFileURL
        guard folder.path.hasPrefix(root + pathSeparator) else { return }
        folder.removeQuietly()
    }
}

/// A drop split by what the reducer does with each part.
public struct BrowseDropPlan: Equatable {
    /// Rows already listed in the folder on screen: moved by id.
    public var listedIDs: [FileItem.ID] = []
    /// Rows this folder does not list (another window): moved by value.
    public var foreignItems: [FileItem] = []
    public var fileURLs: [URL] = []

    var isEmpty: Bool {
        listedIDs.isEmpty && foreignItems.isEmpty && fileURLs.isEmpty
    }

    /// `destination` is the folder the drop lands in. Rows that are that folder, one of its
    /// ancestors or already inside it are dropped from the plan, and so are rows whose drag did not
    /// start in `receiver` (another server or account, or a payload with no identity) and rows
    /// this listing does not show whose path is not a plain relative one (the payload is untrusted).
    public init(drops: [BrowseDrop], listed: [FileItem.ID], destination: String, receiver: DragOrigin) {
        let listedSet = Set(listed)
        var seen: Set<FileItem.ID> = []
        for drop in drops {
            switch drop {
            case let .items(items, origin) where origin == receiver:
                for item in items where Self.canMove(item, into: destination) && seen.insert(item.id).inserted {
                    if listedSet.contains(item.id) {
                        listedIDs.append(item.id)
                    } else if DropPathValidation.isSafe(item) {
                        foreignItems.append(item)
                    }
                }
            case let .file(url) where url.isFileURL:
                fileURLs.append(url)
            case .items, .file:
                break
            }
        }
    }

    public static func canMove(_ item: FileItem, into destination: String) -> Bool {
        item.id != destination && item.path != destination && !destination
            .hasPrefix(item.id + DragConstants.pathSeparator)
    }
}
