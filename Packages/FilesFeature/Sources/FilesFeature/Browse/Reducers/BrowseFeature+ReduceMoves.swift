import ComposableArchitecture
import CoreModels
import FilesClient
import FolderPickerFeature
import Foundation
import Localization
import ShareUploads
import SwiftUI
#if os(iOS)
    import UIKit
#endif

extension BrowseFeature {
    /// Uploads, drops, copy, move, paste, undo and the transfer conflict flow.
    func reduceMoves(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .beginUpload(source):
            guard source.count > 0 else { return .none }
            if Self.shouldUploadDirectlyIntoFolder, case let .documents(urls) = source, !state.directoryPath.isEmpty {
                return stageDirectUpload(urls, destination: state.directoryPath)
            }
            return openUploadReview(source, state: &state)

        case let .searchResultEnclosingFolderTapped(result):
            let reveal = Effect<Action>.send(.delegate(.revealInFolder(
                path: result.path,
                title: result.enclosingFolderTitle,
                itemID: result.id
            )))
            guard result.path == state.directoryPath else { return reveal }
            state.searchQuery = ""
            return .merge(search(&state), reveal)

        case let .itemsDroppedFromOtherWindow(dropped, destination):
            guard state.access?.canReceive(dropped) ?? false else { return .none }
            // Not where they already are, and never into themselves or their own subfolders.
            let items = dropped.filter { item in
                item.path != destination && item.id != destination && !destination.hasPrefix(item.id + "/")
            }
            return runTransfer(&state, retry: TransferRetry(
                items: items, destination: destination, operation: .move, shouldClearClipboard: false
            ))

        case let .filesDroppedOnFolder(urls, folder):
            // Finder files dropped on a folder row go into that folder, as in Finder.
            guard folder.isDirectory, !urls.isEmpty, state.access?.canUpload ?? false else {
                return BrowseDropHandler.discardStagedFiles(urls)
            }
            return stageDirectUpload(urls, destination: folder.id)

        default:
            return reduceUploadReview(&state, action)
        }
    }

    func dropFiles(_ urls: [URL], state: inout State) -> Effect<Action> {
        guard !urls.isEmpty else { return .none }
        return Self.shouldUploadDirectlyIntoFolder
            ? stageDirectUpload(urls, destination: state.directoryPath)
            : openUploadReview(.documents(urls), state: &state)
    }

    static var shouldUploadDirectlyIntoFolder: Bool {
        #if os(macOS)
            true
        #else
            UIDevice.current.userInterfaceIdiom != .phone
        #endif
    }

    func reduceUploadReview(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .filesDropped(urls):
            return dropFiles(urls, state: &state)

        case let .directUploadStaged(files, destination, _):
            guard !files.isEmpty else {
                state.fileActionErrorMessage = L10n.Uploads.stagingFailed
                return .none
            }
            return requestUploads(files, destination: destination, serverURL: state.serverURL)

        case let .receiveSharedFiles(urls):
            guard !urls.isEmpty else { return .none }
            // Settings > Shared Files: a default folder with Upload Without Asking takes them
            // straight there, no sheet.
            let defaults = uploadDefaults.loadActive()
            if let folder = defaults.directFolder {
                return stageDirectUpload(urls, destination: folder)
            }
            if state.uploadReview != nil {
                return .send(.uploadReview(.presented(.stage(.documents(urls)))))
            }
            let review = Action.reviewSharedFiles(urls, startingAt: defaults.folderPath)
            // An open preview would cover the review sheet.
            if state.previewItem != nil {
                return .concatenate(.send(.previewDismissed), .send(review))
            }
            return .send(review)

        case let .reviewSharedFiles(urls, startingAt):
            return openUploadReview(.documents(urls), startingAt: startingAt, state: &state)

        case let .uploadReview(.presented(.delegate(.confirmed(files, destination)))):
            state.uploadReview = nil
            guard !files.isEmpty, !destination.isEmpty else { return .none }
            return requestUploads(Array(files), destination: destination, serverURL: state.serverURL)

        case .uploadReview(.presented(.delegate(.cancelled))):
            // Discard whatever staging already copied: those files are never uploaded now.
            let staged = state.uploadReview?.files.map(\.fileURL) ?? []
            state.uploadReview = nil
            guard !staged.isEmpty else { return .none }
            let uploadStaging = uploadStaging
            return .run { _ in await uploadStaging.discard(staged) }

        case .uploadReview:
            return .none

        default:
            return reduceCopyAndMoveTaps(&state, action)
        }
    }

    func reduceCopyAndMoveTaps(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .copyTapped(item):
            guard state.actions(for: item).canCopy else { return .none }
            state.$clipboard.withLock { $0 = FileClipboard(items: [item], operation: .copy) }
            state.clipboardStagedMessage = L10n.Browse.clipboardCopiedOne(item.name)
            return .none

        case let .moveTapped(item):
            guard state.actions(for: item).canMove else { return .none }
            state.destinationPicker = DestinationPickerFeature.State(serverURL: state.serverURL, items: [item])
            return .none

        case let .copyToTapped(item):
            guard state.actions(for: item).canCopy else { return .none }
            state.destinationPicker = DestinationPickerFeature.State(
                serverURL: state.serverURL,
                items: [item],
                isCopy: true
            )
            return .none

        case .copySelectionToTapped:
            let items = state.selectedItems
            guard state.actions(for: items).canCopy else { return .none }
            state.destinationPicker = DestinationPickerFeature.State(
                serverURL: state.serverURL,
                items: items,
                isCopy: true
            )
            return .none

        default:
            return reduceClipboard(&state, action)
        }
    }

    func reduceClipboard(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .bulkCopyTapped:
            let items = state.selectedItems
            guard state.actions(for: items).canCopy else { return .none }
            state.$clipboard.withLock { $0 = FileClipboard(items: items, operation: .copy) }
            state.clipboardStagedMessage = items.count == 1
                ? L10n.Browse.clipboardCopiedOne(items[0].name)
                : L10n.Browse.clipboardCopiedMany(items.count)
            state.isSelecting = false
            state.selectedItemIDs = []
            return .none

        case .bulkMoveTapped:
            let items = state.selectedItems
            guard state.actions(for: items).canMove else { return .none }
            state.destinationPicker = DestinationPickerFeature.State(serverURL: state.serverURL, items: items)
            leaveSelectMode(&state)
            return .none

        case .clipboardCleared:
            state.$clipboard.withLock { $0 = nil }
            return .none

        case let .pasteTapped(keepItemsAfterCopy):
            return paste(&state, into: state.directoryPath, keepItemsAfterCopy: keepItemsAfterCopy)

        case let .pasteIntoTapped(folder, keepItemsAfterCopy):
            guard folder.isDirectory, state.items[id: folder.id] != nil else { return .none }
            return paste(&state, into: folder.id, keepItemsAfterCopy: keepItemsAfterCopy)

        case let .tableSelectionChanged(ids):
            guard !state.isSelecting else { return .none }
            state.selectedItemIDs = ids
            return .none

        case let .revealItemShown(id):
            guard let reveal = state.reveal, reveal.itemID == id, let item = state.items[id: id] else { return .none }
            state.reveal = nil
            state.scrollTargetID = id
            guard case .open = reveal else { return .send(.tableSelectionChanged([id])) }
            // Its folder first, then the file itself, as a double click on its row would.
            return .concatenate(.send(.tableSelectionChanged([id])), .send(.rowTapped(item)))

        default:
            return reduceUndoRedo(&state, action)
        }
    }

    func reduceUndoRedo(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .scrollTargetShown:
            state.scrollTargetID = nil
            return .none

        case .copySelectionTapped:
            let items = state.selectedItems
            guard state.actions(for: items).canCopy else { return .none }
            state.$clipboard.withLock { $0 = FileClipboard(items: items, operation: .copy) }
            state.clipboardStagedMessage = items.count == 1
                ? L10n.Browse.clipboardCopiedOne(items[0].name)
                : L10n.Browse.clipboardCopiedMany(items.count)
            return .none

        case .cutSelectionTapped:
            let items = state.selectedItems
            guard state.actions(for: items).canMove else { return .none }
            state.$clipboard.withLock { $0 = FileClipboard(items: items, operation: .move) }
            state.clipboardStagedMessage = items.count == 1
                ? L10n.Browse.clipboardCutOne(items[0].name)
                : L10n.Browse.clipboardCutMany(items.count)
            return .none

        case .undoTapped:
            return undo(&state)

        case let .undoResponse(.success(entry)):
            state.isPerformingFileAction = false
            if entry.isRedoable {
                state.$redoStack.withLock { $0.record(entry) }
            }
            state.selectChanged(entry, isUndone: true)
            return contentsChanged(by: entry)

        case .redoTapped:
            return redo(&state)

        default:
            return reduceSelectionActions(&state, action)
        }
    }
}

extension BrowseFeature {
    func contentsChanged(by entry: FileUndoEntry) -> Effect<Action> {
        .merge(
            .send(.delegate(.directoryContentsChanged)),
            entry.isFolderRelocation ? .send(.delegate(.favoritesChanged)) : .none
        )
    }
}

extension FileUndoEntry {
    var isTrashing: Bool {
        if case .trashed = kind {
            true
        } else {
            false
        }
    }

    var isFolderRelocation: Bool {
        switch kind {
        case let .moved(items): items.contains { $0.item.isDirectory }
        case let .renamed(item, _): item.isDirectory
        case let .trashed(items): items.contains { $0.item.isDirectory }
        case .created, .madeNew: false
        }
    }
}

extension BrowseFeature.State {
    mutating func selectChanged(_ entry: FileUndoEntry, isUndone: Bool) {
        switch entry.kind {
        case let .renamed(item, previousName) where item.path == directoryPath:
            reveal = .select(isUndone ? item.changing(name: previousName).id : item.id)
        case let .trashed(items) where isUndone:
            if let restored = items.first(where: { $0.item.path == directoryPath }) {
                reveal = .select(restored.item.id)
            }
        default:
            break
        }
    }

    func folderItem(now: Date) -> FileItem? {
        let parts = directoryPath.split(separator: "/").map(String.init)
        guard let name = parts.last else { return nil }
        return FileItem(
            name: name,
            path: parts.dropLast().joined(separator: "/"),
            dateModified: now,
            size: 0,
            kind: FileItem.directoryKind
        )
    }
}
