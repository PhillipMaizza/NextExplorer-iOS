import ComposableArchitecture
import CoreModels
import FilesClient
import FolderPickerFeature
import Foundation
import Localization
import SwiftUI

extension BrowseFeature {
    /// Rename, delete, favorite, create, extract, compress, share and download one item.
    func reduceItemActions(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .renameTapped(item):
            guard state.actions(for: item).canRename else { return .none }
            state.renameSheetItem = item
            return .none

        case let .deleteTapped(item):
            guard state.actions(for: item).canDelete else { return .none }
            state.deleteConfirmationItem = item
            state.deleteImpactCheck = .checking
            return checkDeleteImpact(&state, items: [item])

        case let .favoriteToggleButtonTapped(item):
            // Mirrors the real server: `favoritesService.validatePath` 400s on anything
            // that isn't a directory, so files never get a favorites entry point.
            guard item.isDirectory, state.hasLoadedFavorites else { return .none }
            return toggleFavorite(&state, item: item)

        case let .favoriteToggleResponse(.success(result)):
            if result.isFavorite {
                state.favoritePaths.insert(result.path)
            } else {
                state.favoritePaths.remove(result.path)
            }
            return .send(.delegate(.favoritesChanged))

        case let .favoriteToggleResponse(.failure(error)):
            state.fileActionErrorMessage = error.userMessage
            return .none

        case .renameCancelled:
            state.renameSheetItem = nil
            return .none

        case let .renameConfirmed(newName):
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
        case .previewDownloadsToastTapped:
            return .merge(.send(.previewDismissed), sendAfterSettle(state, .delegate(.openDownloadsTapped)))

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
            return .merge(.send(.previewDismissed), sendAfterSettle(state, .delegate(.goToSharedTab)))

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
            renameInSearch(&state, from: result.originalID, to: result.renamed)
            // A rename from a preview keeps the cover up: repoint it at the renamed item
            // so its title/actions follow.
            if state.previewItem?.id == result.originalID {
                state.previewItem = result.renamed
            }
            syncListingCache(state)
            let favoritesSync: Effect<Action> = repointFavorites(
                &state,
                from: result.originalID,
                to: result.renamed.id
            ) ? .send(.delegate(.favoritesChanged)) : .none
            // The Mac inspector follows the rename instead of showing the old path.
            if state.infoItem?.id == result.originalID {
                return .merge(loadInfo(&state, item: result.renamed), favoritesSync)
            }
            return favoritesSync

        case let .renameResponse(.failure(error)):
            state.isPerformingFileAction = false
            if state.renameSurface != .sheet {
                state.renameSheetItem = nil
            }
            state.fileActionErrorMessage = error.userMessage
            return refetchAfterAmbiguousFailure(&state, error)

        default:
            return reduceNewFolder(&state, action)
        }
    }

    func reduceNewFolder(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .newFolderTapped:
            // The menu hides it where the folder refuses new folders; a keyboard shortcut
            // must not get past that either.
            guard state.canCreateFolderHere else { return .none }
            state.isNewFolderSheetPresented = true
            return .none

        case .newFolderCancelled:
            state.isNewFolderSheetPresented = false
            return .none

        case let .newFolderConfirmed(name):
            return confirmNewFolder(&state, name: name)

        case let .newFolderResponse(.success(folder)):
            state.isPerformingFileAction = false
            state.isNewFolderSheetPresented = false
            state.items.append(folder)
            state.selectedItemIDs = [folder.id]
            state.scrollTargetID = folder.id
            recordUndo(&state, FileUndoEntry(.madeNew(folder)))
            syncListingCache(state)
            state.createdFolderIDs.insert(folder.id)
            return .none

        case let .newFolderResponse(.failure(error)):
            state.isPerformingFileAction = false
            // Keep the sheet open (mirrors rename) so a server rejection (a name taken, a
            // permission) leaves the typed name in place for the user to correct and retry.
            state.fileActionErrorMessage = error.userMessage
            return .none

        default:
            return reduceNewFileStart(&state, action)
        }
    }

    func reduceNewFileStart(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .newFileTapped:
            guard state.canCreateFileHere else { return .none }
            state.isNewFileSheetPresented = true
            let serverURL = state.serverURL
            let filesClient = filesClient
            return .run { send in
                if let extensions = try? await filesClient.serverFeatures(serverURL).editorExtensions,
                   !extensions.isEmpty
                {
                    await send(.newFileExtensionsLoaded(extensions))
                }
            }
            .cancellable(id: state.cancelID(.newFileExtensions), cancelInFlight: true)

        case .newFileCancelled:
            state.isNewFileSheetPresented = false
            return .cancel(id: state.cancelID(.newFileExtensions))

        case let .newFileExtensionsLoaded(extensions):
            state.newFileServerExtensions = extensions
            return .none

        case let .newFileConfirmed(name):
            return confirmNewFile(&state, name: name)

        default:
            return reduceNewFileFinishAndDelete(&state, action)
        }
    }

    func extract(
        _ state: inout State,
        _ item: FileItem,
        operation: @escaping @Sendable (FilesClient, URL) async throws -> [FileItem]
    ) -> Effect<Action> {
        guard !state.isPerformingFileAction, state.actions(for: item).canExtract else { return .none }
        state.isPerformingFileAction = true
        state.fileActionProgressMessage = L10n.Browse.progressExtracting
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            try await send(.extractResponse(apiResult { try await operation(filesClient, serverURL) }))
        }
    }

    func extractZip(
        _ state: inout State,
        _ prompt: ArchivePasswordPrompt,
        password: String?
    ) -> Effect<Action> {
        guard !state.isPerformingFileAction, state.actions(for: prompt.item).canExtract else { return .none }
        state.isPerformingFileAction = true
        state.fileActionProgressMessage = L10n.Browse.progressExtracting
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            let result = try await apiResult {
                switch prompt.destination {
                case .newFolder: try await [filesClient.extractZip(serverURL, prompt.item, password)]
                case .currentFolder: try await filesClient.extractZipHere(serverURL, prompt.item, password)
                }
            }
            switch result {
            case .failure(.archivePasswordRequired), .failure(.archiveInvalidPassword):
                return await send(.archivePasswordRequired(prompt))
            default:
                break
            }
            await send(.extractResponse(result))
        }
    }

    func compress(_ state: inout State, items: [FileItem]) -> Effect<Action> {
        guard !state.isPerformingFileAction, state.actions(for: items).canCompress else { return .none }
        state.isPerformingFileAction = true
        state.fileActionProgressMessage = L10n.Browse.progressCompressing
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            try await send(.compressResponse(apiResult { try await filesClient.compressItems(serverURL, items) }))
        }
    }
}
