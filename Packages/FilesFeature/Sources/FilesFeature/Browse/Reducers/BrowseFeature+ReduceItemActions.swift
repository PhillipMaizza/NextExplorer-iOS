import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSettings
import FilesSupport
import Foundation
import Localization
import SwiftUI

extension BrowseFeature {
    /// Rename, delete, favorite, create, extract, compress, share and download one item.
    func reduceItemActions(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .renameButtonTapped(item):
            guard state.actions(for: item).canRename else { return .none }
            state.renameSheetItem = item
            return .none

        case let .deleteButtonTapped(item):
            guard state.actions(for: item).canDelete else { return .none }
            return .send(.delete(.deleteRequested(.item(item))))

        case let .favoriteToggleButtonTapped(item):
            // Mirrors the real server: `favoritesService.validatePath` 400s on anything
            // that isn't a directory, so files never get a favorites entry point.
            guard item.isDirectory, state.hasLoadedFavorites else { return .none }
            return toggleFavorite(&state, item: item)

        case let .favoriteToggleResponse(.success(result), path):
            state.togglingFavoritePaths.remove(path)
            if result.isFavorite {
                state.favoritePaths.insert(result.path)
            } else {
                state.favoritePaths.remove(result.path)
            }
            return .send(.delegate(.tab(.favoritesChanged)))

        case let .favoriteToggleResponse(.failure(error), path):
            state.togglingFavoritePaths.remove(path)
            state.fileActionErrorMessage = error.message(titled: L10n.Error.favoriteFailed)
            return .none

        case .renameCancelled:
            state.renameSheetItem = nil
            return .none

        case let .renameSheetChanged(item):
            if item == nil {
                state.renameSheetItem = nil
            }
            return .none

        case let .renameConfirmed(newName):
            state.fileActionErrorMessage = nil
            return confirmRename(&state, newName: newName)

        default:
            return reducePreviewShortcuts(&state, action)
        }
    }

    func sendAfterSettle(_ state: State, _ action: Action) -> Effect<Action> {
        let clock = clock
        return .run { send in
            try await clock.sleep(for: Constants.previewActionSettleDelay)
            await send(action)
        }
        .cancellable(id: state.cancelID(.previewDeferredAction), cancelInFlight: true)
    }

    func reducePreviewShortcuts(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .previewDownloadsToastButtonTapped:
            return .merge(.send(.previewDismissed), sendAfterSettle(state, .delegate(.openDownloadsButtonTapped)))

        case let .shareTargetChanged(item):
            state.shareTarget = item
            return .none

        case .presentedChanged(.upload(.cameraRequested)):
            return .run { [cameraAccess] send in
                await send(.presentedChanged(.upload(cameraAccess.resolvedUploadPicker())))
            }

        case let .presentedChanged(presented):
            state.presented = presented
            return .none

        case let .toastRaised(kind):
            state.toast.raise(kind)
            return .none

        case .toastDismissed:
            state.toast.dismiss()
            return .none

        case let .inspectorToastRaised(kind):
            state.raiseInspectorToast(kind)
            return .none

        case .padToastDismissed:
            state.padToast.dismiss()
            return .none

        case .goToSharedTabFromPreview:
            return .merge(.send(.previewDismissed), sendAfterSettle(state, .delegate(.tab(.goToSharedTab))))

        default:
            return reduceRenameResponse(&state, action)
        }
    }

    func reduceRenameResponse(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .renameResponse(.success(result)):
            state.isPerformingFileAction = false
            state.renameSheetItem = nil
            let previousName = state.items[id: result.originalID]?.name ?? (result.originalID as NSString)
                .lastPathComponent
            recordUndo(&state, FileUndoEntry(.renamed(result.renamed, previousName: previousName)))
            if let index = state.items.index(id: result.originalID) {
                state.items.remove(at: index)
                state.items.insert(result.renamed, at: index)
            }
            if state.selectedItemIDs.remove(result.originalID) != nil {
                state.selectedItemIDs.insert(result.renamed.id)
            }
            // A rename from a preview keeps the cover up: repoint it at the renamed item
            // so its title/actions follow.
            syncListingCache(state)
            let favoritesSync: Effect<Action> = repointFavorites(
                &state,
                from: result.originalID,
                to: result.renamed.id
            ) ? .send(.delegate(.tab(.favoritesChanged))) : .none
            // The Mac inspector follows the rename instead of showing the old path.
            let searchRename: Effect<Action> = state.hasSearchState
                ? .send(.search(.hitRenamed(from: result.originalID, to: result.renamed)))
                : .none
            let repoint: Effect<Action> = state.previewItem?.id == result.originalID
                ? .send(.preview(.itemRenamed(from: result.originalID, to: result.renamed)))
                : .none
            if state.infoItem?.id == result.originalID {
                return .merge(searchRename, repoint, loadInfo(item: result.renamed), favoritesSync)
            }
            return .merge(searchRename, repoint, favoritesSync)

        case let .renameResponse(.failure(error)):
            state.isPerformingFileAction = false
            if state.renameSurface != .sheet {
                state.renameSheetItem = nil
            }
            state.fileActionErrorMessage = error.userMessage
            return refetchAfterAmbiguousFailure(&state, error)

        default:
            return reduceNewItem(&state, action)
        }
    }

    func reduceNewItem(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .newFolderButtonTapped:
            return state.canCreateFolderHere ? .send(.newItem(.newFolderSheetRequested)) : .none

        case .newFileButtonTapped:
            return state.canCreateFileHere ? .send(.newItem(.newFileSheetRequested)) : .none

        case let .newFolderConfirmed(name):
            state.fileActionErrorMessage = nil
            return .send(.newItem(.createFolder(name, screenWork: state.inFlight)))

        case let .newFileConfirmed(name):
            state.fileActionErrorMessage = nil
            return .send(.newItem(.createFile(name, screenWork: state.inFlight)))

        case let .newItem(.delegate(delegate)):
            return applyNewItem(&state, delegate)

        default:
            return reduceDeleteOutcome(&state, action)
        }
    }

    func applyNewItem(_ state: inout State, _ delegate: BrowseNewItemFeature.Action.Delegate) -> Effect<Action> {
        let (item, opensEditor): (FileItem, Bool)
        switch delegate {
        case let .created(created, opens):
            (item, opensEditor) = (created, opens)
        case let .failed(error):
            state.fileActionErrorMessage = error.userMessage
            return .none
        }
        state.items.append(item)
        state.selectedItemIDs = [item.id]
        state.scrollTargetID = item.id
        recordUndo(&state, FileUndoEntry(.madeNew(item)))
        syncListingCache(state)
        guard opensEditor else {
            state.createdFolderIDs.insert(item.id)
            return .none
        }
        return .merge(.send(.preview(.fileCreated(item.id))), sendAfterSettle(state, .rowButtonTapped(item)))
    }

    func extract(_ state: State, _ item: FileItem, _ extraction: BrowseArchiveFeature.Extraction) -> Effect<Action> {
        state.actions(for: item).canExtract
            ? .send(.archive(.extractRequested(extraction, screenWork: state.inFlight)))
            : .none
    }

    func compress(_ state: State, items: [FileItem]) -> Effect<Action> {
        state.actions(for: items).canCompress
            ? .send(.archive(.compressRequested(items, screenWork: state.inFlight)))
            : .none
    }
}
