import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Foundation
import NXTFoundation

extension BrowseFeature {
    func toggleFavorite(_ state: inout State, item: FileItem) -> Effect<Action> {
        let serverURL = state.serverURL
        let path = item.id
        let isCurrentlyFavorite = state.favoritePaths.contains(path)
        let filesClient = filesClient
        return .run { send in
            try await send(.favoriteToggleResponse(apiResult {
                if isCurrentlyFavorite {
                    try await filesClient.removeFavorite(serverURL, path)
                } else {
                    _ = try await filesClient.addFavorite(serverURL, path)
                }
                return FavoriteToggleResult(path: path, isFavorite: !isCurrentlyFavorite)
            }))
        }
        // A second tap on the same star before the first resolves supersedes it, so a rapid
        // double tap can never fire two competing add/remove requests for one path.
        .cancellable(id: state.cancelID(.favorite(path)), cancelInFlight: true)
    }

    func confirmRename(_ state: inout State, newName: String) -> Effect<Action> {
        guard !state.isPerformingFileAction, let item = state.renameSheetItem else { return .none }
        let trimmedName = newName.trimmed
        guard !trimmedName.isEmpty, trimmedName != item.name else {
            state.renameSheetItem = nil
            return .none
        }
        // The sheet blocks these already; the Mac's in place rename reports them like Finder.
        if let reason = FileNameValidation.errorMessage(forTrimmed: trimmedName) {
            state.renameSheetItem = nil
            state.fileActionErrorMessage = reason
            return .none
        }
        state.isPerformingFileAction = true
        let serverURL = state.serverURL
        let filesClient = filesClient
        let originalID = item.id
        return .run { send in
            try await send(.renameResponse(apiResult {
                try await RenameResult(
                    originalID: originalID,
                    renamed: filesClient.renameItem(serverURL, item, trimmedName)
                )
            }), animation: DSMotion.listDiff)
        }
    }

    /// Drops the rows a delete removed, keeps the ones the trash refused for the follow up
    /// prompt, and announces what went to the trash.
    func applyDeleteResult(_ state: inout State, _ result: DeleteResult) -> Effect<Action> {
        var hasFavorited = false
        let dropFromSearch: Effect<Action> = state.hasSearchState
            ? .send(.search(.resultsDropped(Set(result.removedIDs))))
            : .none
        for itemID in result.removedIDs {
            state.items.remove(id: itemID)
            if repointFavorites(&state, from: itemID, to: nil) {
                hasFavorited = true
            }
        }
        if !result.trashed.isEmpty {
            recordUndo(&state, FileUndoEntry(.trashed(result.trashed)))
        }
        if result.trashedCount > 0 {
            state.trashNotice = MovedToTrashNotice(
                count: result.trashedCount,
                sequence: (state.trashNotice?.sequence ?? 0) + 1
            )
        }
        if !result.removedIDs.isEmpty {
            syncListingCache(state)
        }
        return .merge(dropFromSearch, hasFavorited ? .send(.delegate(.tab(.favoritesChanged))) : .none)
    }

    func repointFavorites(_ state: inout State, from path: String, to newPath: String?) -> Bool {
        let touched = state.favoritePaths.filter { $0 == path || $0.hasPrefix(path + "/") }
        guard !touched.isEmpty else { return false }
        state.favoritePaths.subtract(touched)
        if let newPath {
            state.favoritePaths.formUnion(touched.map { newPath + $0.dropFirst(path.count) })
        }
        return true
    }

    /// Every selected directory is toggled, mirroring the single item context menu action:
    /// already favorited directories are removed, the rest are added. Best effort per item,
    /// matching the same philosophy the sign out flow already uses elsewhere: one failure
    /// shouldn't block toggling the rest.
    func startBulkFavorite(_ state: inout State) -> Effect<Action> {
        guard !state.isBulkActionInFlight else { return .none }
        // Listing order, not Set order: the server sees the favorites in the order the user sees the rows.
        let targets = state.selectedItems.filter(\.isDirectory)
        guard !targets.isEmpty else { return .none }
        state.isBulkActionInFlight = true
        let serverURL = state.serverURL
        let favoritePaths = state.favoritePaths
        let filesClient = filesClient
        return .run { send in
            var added: [String] = []
            var removed: [String] = []
            var failedCount = 0
            for item in targets {
                let isCurrentlyFavorite = favoritePaths.contains(item.id)
                if isCurrentlyFavorite {
                    if await (try? filesClient.removeFavorite(serverURL, item.id)) != nil {
                        removed.append(item.id)
                    } else {
                        failedCount += 1
                    }
                } else {
                    if await (try? filesClient.addFavorite(serverURL, item.id)) != nil {
                        added.append(item.id)
                    } else {
                        failedCount += 1
                    }
                }
            }
            await send(.bulkFavoriteResponse(BulkFavoriteToggleResult(
                added: added, removed: removed, failedCount: failedCount, totalCount: targets.count
            )))
        }
    }
}
