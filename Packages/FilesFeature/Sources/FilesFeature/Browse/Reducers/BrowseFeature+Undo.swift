import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import NetworkClient

extension BrowseFeature {
    /// A confirmed copy or move: show its outcome in this listing right away (the refresh that
    /// follows confirms it), and record how to undo it.
    func applyTransfer(_ state: inout State, outcome: TransferOutcome, sources: [FileItem]) {
        let destination = Self.trimmedPath(outcome.result.destination)
        let sourcesByID = Dictionary(sources.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let landed: [(source: FileItem, item: FileItem)] = outcome.result.items.compactMap { entry in
            guard !entry.isSkipped, let source = sourcesByID[Self.trimmedPath(entry.from)] else { return nil }
            let path = Self.trimmedPath(entry.to)
            let item = FileItem(
                name: (path as NSString).lastPathComponent,
                path: destination,
                dateModified: outcome.operation == .copy ? date.now : source.dateModified,
                size: source.size,
                kind: source.kind,
                supportsThumbnail: source.supportsThumbnail
            )
            return (source, item)
        }
        guard !landed.isEmpty else { return }

        if outcome.operation == .move {
            for pair in landed where pair.source.path == state.directoryPath {
                state.items.remove(id: pair.source.id)
            }
        }
        if destination == state.directoryPath {
            for pair in landed where state.items[id: pair.item.id] == nil {
                state.items.append(pair.item)
            }
            state.selectedItemIDs = Set(landed.map(\.item.id))
            state.scrollTargetID = landed.first?.item.id
        }

        switch outcome.operation {
        case .copy:
            recordUndo(&state, FileUndoEntry(.created(landed.map(\.item))))
        case .move:
            recordUndo(&state, FileUndoEntry(.moved(landed.map {
                FileUndoEntry.MovedItem(item: $0.item, originalParent: $0.source.path)
            })))
        }
    }

    /// Records a new operation for ⌘Z. A new operation ends the redo history, as everywhere else.
    func recordUndo(_ state: inout State, _ entry: FileUndoEntry) {
        state.$undoStack.withLock { $0.record(entry) }
        state.$redoStack.withLock { $0 = [] }
    }

    /// Reverses the most recent recorded operation on the server, then refreshes every open
    /// folder. Nothing to undo, or one already running, does nothing.
    func undo(_ state: inout State) -> Effect<Action> {
        guard !state.isPerformingFileAction, let entry = state.undoStack.last else { return .none }
        state.$undoStack.withLock { _ = $0.popLast() }
        state.isPerformingFileAction = true
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            let left = LockIsolated(entry)
            let result = try await apiResult {
                switch entry.kind {
                case let .created(items):
                    _ = try await filesClient.deleteItems(serverURL, items, false, nil)
                case let .madeNew(item):
                    _ = try await filesClient.deleteItems(serverURL, [item], false, nil)
                case let .moved(moves):
                    return try await Self.moveGroups(moves, by: \.originalParent, left: left) { group, parent in
                        try await filesClient.transferItems(serverURL, group.map(\.item), parent, .move, nil)
                    }
                case let .renamed(item, previousName):
                    _ = try await filesClient.renameItem(serverURL, item, previousName)
                case let .trashed(items):
                    let result = try await filesClient
                        .restoreTrash(serverURL, .items(items.map(\.trashID)), nil, .restore) { _ in }
                    return try Self.restored(items, by: result)
                }
                return entry
            }
            if case let .failure(error) = result, error.shouldRepeatRest {
                await send(.undoLeftToRepeat(left.value))
            }
            await send(.undoResponse(result))
        }
    }

    /// Does the most recently undone move, rename or new item again, then refreshes every open folder.
    /// The entry goes back on the undo stack once the server has done it.
    func redo(_ state: inout State) -> Effect<Action> {
        guard !state.isPerformingFileAction, let entry = state.redoStack.last else { return .none }
        state.$redoStack.withLock { _ = $0.popLast() }
        state.isPerformingFileAction = true
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            let left = LockIsolated(entry)
            let result = try await apiResult {
                switch entry.kind {
                case .created:
                    return entry
                case let .madeNew(item):
                    // The server picks a free name, so the next undo deletes what it made this time.
                    let made = item.isDirectory
                        ? try await filesClient.createFolder(serverURL, item.path, item.name)
                        : try await filesClient.createFile(serverURL, item.path, item.name)
                    return FileUndoEntry(.madeNew(made))
                case let .moved(moves):
                    // Undone, each item sits in its old parent again: move it back where it went.
                    return try await Self.moveGroups(moves, by: \.item.path, left: left) { group, destination in
                        let items = group.map { $0.item.changing(path: $0.originalParent) }
                        return try await filesClient.transferItems(serverURL, items, destination, .move, nil)
                    }
                case let .renamed(item, previousName):
                    _ = try await filesClient.renameItem(serverURL, item.changing(name: previousName), item.name)
                case let .trashed(trashed):
                    let items = trashed.map(\.item)
                    let outcome = try await filesClient.deleteItems(serverURL, items, false, nil)
                    return FileUndoEntry(.trashed(outcome.trashed(of: items)))
                }
                return entry
            }
            if case let .failure(error) = result, error.shouldRepeatRest {
                await send(.redoLeftToRepeat(left.value))
            }
            await send(.redoResponse(result))
        }
    }

    private static func moveGroups(
        _ moves: [FileUndoEntry.MovedItem],
        by folder: (FileUndoEntry.MovedItem) -> String,
        left: LockIsolated<FileUndoEntry>,
        move: ([FileUndoEntry.MovedItem], String) async throws -> TransferResult
    ) async throws -> FileUndoEntry {
        var groups = Dictionary(grouping: moves, by: folder).sorted { $0.key < $1.key }
        var moved: [FileUndoEntry.MovedItem] = []
        while let (destination, group) = groups.first {
            let landed = try await move(group, destination).items.filter { !$0.isSkipped }.map(\.to)
            moved += zip(group, landed.count == group.count ? landed : group.map(\.item.name)).map { move, path in
                FileUndoEntry.MovedItem(
                    item: move.item.changing(name: (path as NSString).lastPathComponent),
                    originalParent: move.originalParent
                )
            }
            groups.removeFirst()
            let rest = groups.flatMap(\.value)
            left.setValue(FileUndoEntry(.moved(rest)))
        }
        return FileUndoEntry(.moved(moved))
    }

    static func restored(
        _ trashed: [FileUndoEntry.TrashedItem],
        by result: TrashActionResult
    ) throws -> FileUndoEntry {
        let restored = trashed.compactMap { trashedItem -> FileUndoEntry.TrashedItem? in
            guard let entry = result.items.first(where: { $0.key == trashedItem.trashID }),
                  entry.status == .restored else { return nil }
            let name = entry.restoredName ?? trashedItem.item.name
            return FileUndoEntry.TrashedItem(item: trashedItem.item.changing(name: name), trashID: trashedItem.trashID)
        }
        guard !restored.isEmpty else {
            throw FilesClientError.serverMessage(
                statusCode: HTTPStatus.conflict.rawValue,
                message: (result.failed.first?.status ?? .unknown).reason
            )
        }
        return FileUndoEntry(.trashed(restored))
    }

    static func trimmedPath(_ path: String) -> String {
        path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }
}

private extension FilesClientError {
    var shouldRepeatRest: Bool {
        switch self {
        case .offline, .network, .sessionExpired, .rateLimited: true
        default: false
        }
    }
}
