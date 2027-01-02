import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Foundation
import Localization
import ShareUploads
import SwiftUI

extension BrowseFeature {
    /// Drops, copy, move, paste, undo and the transfer conflict flow.
    func reduceMoves(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .searchResultEnclosingFolderButtonTapped(result):
            let reveal = Effect<Action>.send(.delegate(.revealInFolder(
                path: result.path,
                title: result.enclosingFolderTitle,
                itemID: result.id
            )))
            guard result.path == state.directoryPath else { return reveal }
            return .merge(clearingSearch(state), reveal)

        case let .itemsDroppedFromOtherWindow(dropped, destination):
            guard state.access?.canReceive(dropped) ?? false else { return .none }
            // Not where they already are, and never into themselves or their own subfolders.
            let items = dropped.filter { item in
                item.path != destination && item.id != destination && !destination.hasPrefix(item.id + "/")
            }
            return runTransfer(state, TransferRetry(
                items: items, destination: destination, operation: .move, shouldClearClipboard: false
            ))

        default:
            return reduceUploadDelegates(&state, action)
        }
    }

    func reduceUploadDelegates(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .uploads(.delegate(.uploadRequested(files))):
            return .send(.delegate(.tab(.uploadRequested(files))))

        case .uploads(.delegate(.stagingFailed)):
            state.fileActionErrorMessage = L10n.Uploads.stagingFailed
            return .none

        case let .uploads(.delegate(.reviewWanted(urls, startingAt))):
            let chosen = startingAt.flatMap { $0.isEmpty ? nil : $0 }
            let folder = chosen ?? (state.access?.canUpload == false ? "" : nil)
            let review = Effect<Action>.send(.uploads(.reviewSharedFiles(urls, startingAt: folder)))
            return state.previewItem == nil ? review : .concatenate(.send(.previewDismissed), review)

        case let .uploads(.delegate(.folderDropWanted(urls, folder))):
            guard state.access?.canUpload ?? false else { return BrowseDropHandler.discardStagedFiles(urls) }
            return .send(.uploads(.folderDropAllowed(urls, folder: folder)))

        case .uploads:
            return .none

        default:
            return reduceCopyAndMoveTaps(&state, action)
        }
    }

    func reduceCopyAndMoveTaps(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .copyButtonTapped(item):
            guard state.actions(for: item).canCopy else { return .none }
            state.$clipboard.withLock { $0 = FileClipboard(items: [item], operation: .copy) }
            state.clipboardStagedMessage = L10n.Browse.clipboardReadyOne(item.name)
            return .none

        case let .moveButtonTapped(item):
            guard state.actions(for: item).canMove else { return .none }
            return .send(.transfer(.pickDestination([item], isCopy: false)))

        case let .copyToButtonTapped(item):
            guard state.actions(for: item).canCopy else { return .none }
            return .send(.transfer(.pickDestination([item], isCopy: true)))

        case .copySelectionToButtonTapped:
            let items = state.selectedItems
            guard state.actions(for: items).canCopy else { return .none }
            return .send(.transfer(.pickDestination(items, isCopy: true)))

        default:
            return reduceClipboard(&state, action)
        }
    }

    func reduceClipboard(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .bulkCopyButtonTapped, .copySelectionButtonTapped:
            let items = state.selectedItems
            guard state.actions(for: items).canCopy else { return .none }
            state.$clipboard.withLock { $0 = FileClipboard(items: items, operation: .copy) }
            state.clipboardStagedMessage = items.count == 1
                ? L10n.Browse.clipboardReadyOne(items[0].name)
                : L10n.Browse.clipboardReadyMany(items.count)
            leaveSelectMode(&state)
            return .none

        case .bulkMoveButtonTapped:
            let items = state.selectedItems
            guard state.actions(for: items).canMove else { return .none }
            leaveSelectMode(&state)
            return .send(.transfer(.pickDestination(items, isCopy: false)))

        case .clipboardCleared:
            state.$clipboard.withLock { $0 = nil }
            return .none

        case let .pasteButtonTapped(keepItemsAfterCopy):
            return paste(&state, into: state.directoryPath, keepItemsAfterCopy: keepItemsAfterCopy)

        case let .pasteIntoButtonTapped(folder, keepItemsAfterCopy):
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
            guard case .open = reveal else { return highlight(&state, id) }
            // Its folder first, then the file itself, as a double click on its row would.
            return .concatenate(.send(.tableSelectionChanged([id])), .send(.rowButtonTapped(item)))

        default:
            return reduceUndoRedo(&state, action)
        }
    }

    func highlight(_ state: inout State, _ id: FileItem.ID) -> Effect<Action> {
        state.highlightedItemID = id
        if state.displayedItems[id: id] == nil {
            state.selectedFolderCategories = []
        }
        return .merge(
            state.isSearching ? clearingSearch(state) : .none,
            .send(.tableSelectionChanged([id])),
            .run { [clock] send in
                try await clock.sleep(for: Constants.revealHighlightDuration)
                await send(.revealHighlightEnded, animation: DSMotion.fadeOut)
            }
            .cancellable(id: CancelID.revealHighlight, cancelInFlight: true)
        )
    }

    func reduceUndoRedo(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .scrollTargetShown:
            state.scrollTargetID = nil
            return .none

        case .revealHighlightEnded:
            state.highlightedItemID = nil
            return .none

        case .cutSelectionButtonTapped:
            let items = state.selectedItems
            guard state.actions(for: items).canMove else { return .none }
            state.$clipboard.withLock { $0 = FileClipboard(items: items, operation: .move) }
            state.clipboardStagedMessage = items.count == 1
                ? L10n.Browse.clipboardCutOne(items[0].name)
                : L10n.Browse.clipboardCutMany(items.count)
            leaveSelectMode(&state)
            return .none

        case .undoButtonTapped:
            return undo(&state)

        case let .undoResponse(.success(entry)):
            state.isPerformingFileAction = false
            if entry.isRedoable {
                state.$redoStack.withLock { $0.record(entry) }
            }
            state.selectChanged(entry, isUndone: true)
            return contentsChanged(by: entry)

        case .redoButtonTapped:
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
            entry.isFolderRelocation ? .send(.delegate(.tab(.favoritesChanged))) : .none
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

    var isLaunchFolderOpen: Bool {
        launchFolder != nil && launchFolder == folderItem(now: FileItem.unknownDate)?.id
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
