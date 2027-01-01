import ComposableArchitecture
import CoreModels
import FilesClient
import FolderPickerFeature
import Foundation
import SwiftUI

extension BrowseFeature {
    /// The info and permissions sheets, the file preview and the text editor.
    func reduceInfo(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .infoTapped(item):
            let load = loadInfo(&state, item: item)
            if state.isSearching, let hit = state.searchResults?.first(where: { $0.id == item.id }) {
                state.infoSource = .search(hit)
            }
            return load

        #if os(iOS)
            case let .versionsTapped(item):
                guard state.isVersionsEnabled, !item.isDirectory else { return .none }
                state.versionsItem = item
                return closeInfo(&state)

            case .versionsClosed:
                state.versionsItem = nil
                return .none
        #endif

        case let .permissionsTapped(item):
            guard state.actions(for: item).canEditPermissions else { return .none }
            state.permissions = PermissionsFeature.State(serverURL: state.serverURL, item: item)
            return .none

        case .permissions:
            return .none

        case .infoDismissed:
            return closeInfo(&state)

        case let .infoMetadataResponse(.success(metadata)):
            state.infoPhase = .loaded
            state.infoMetadata = metadata
            if state.isInfoFromSearch, let item = state.infoItem, item.size != metadata.size {
                state.infoItem = item.changing(dateModified: metadata.dateModified, size: metadata.size)
            }
            return .none

        case let .infoMetadataResponse(.failure(error)):
            state.infoPhase = .failed(error.userMessage)
            return .none

        default:
            return reduceInfoLoads(&state, action)
        }
    }

    func reduceInfoLoads(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .infoPermissionsRequested:
            state.infoPermissions = nil
            guard let item = state.infoItem else { return .cancel(id: state.cancelID(.infoPermissions)) }
            return FileInfoLoad.permissionsEffect(
                path: item.id,
                serverURL: state.serverURL,
                response: Action.infoPermissionsLoaded
            )
            .cancellable(id: state.cancelID(.infoPermissions), cancelInFlight: true)

        case let .infoPermissionsLoaded(permissions):
            state.infoPermissions = permissions
            return .none

        case .sharedLinksRequested:
            guard state.infoItem != nil else { return .none }
            return FileInfoLoad.sharedLinksEffect(serverURL: state.serverURL, response: Action.sharedLinksLoaded)
                .cancellable(id: state.cancelID(.sharedLinks), cancelInFlight: true)

        case let .sharedLinksLoaded(links):
            state.sharedLinks = links
            return .none

        default:
            return reduceFolderUsageAndPreviewClose(&state, action)
        }
    }

    func reduceFolderUsageAndPreviewClose(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .infoUsageResponse(.success(usage)):
            // Kept only when the server actually reported disk figures: a denied path
            // answers all zeros, which the "Server disk" section shouldn't show.
            state.infoUsage = usage.isMeaningful ? usage : nil
            return .none

        case .infoUsageResponse(.failure):
            return .none

        case .previewDismissed:
            if state.hasOpenOfficeEditor {
                return .send(.officeEditor(.presented(.closeTapped)))
            }
            state.newlyCreatedFileID = nil
            state.previewItem = nil
            state.isPreviewOutsideListing = false
            state.previewFileURL = nil
            state.previewPhase = .idle
            state.textContent = nil
            state.textPhase = .idle
            state.textSaveError = nil
            state.textSaveConflict = nil
            state.isPreviewEditing = false
            state.officeEditor = nil
            return .merge(.cancel(id: state.cancelID(.preview)), .cancel(id: state.cancelID(.googleDocsPointer)))

        case .officeEditor(.presented(.delegate(.closed))):
            guard let editor = state.officeEditor,
                  editor.sessionID != nil,
                  state.items[id: editor.item.id] != nil
            else { return .send(.previewDismissed) }
            return .merge(.send(.previewDismissed), load(&state))

        case .officeEditor(.presented(.delegate(.unavailableOffline))):
            state.officeEditor = nil
            guard let item = state.previewItem else { return .none }
            return openPreview(&state, item: item)

        default:
            return reducePreviewFileAndText(&state, action)
        }
    }

    func reducePreviewFileAndText(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .previewEditTapped(item):
            // The gallery swiped to this file, so it becomes the preview; a fresh read so the
            // edit starts from what the server holds now.
            state.previewItem = item
            state.isPreviewEditing = true
            state.previewFileURL = nil
            state.previewPhase = .idle
            return loadTextContent(&state, item: item)

        case .previewEditorClosed:
            // Back to the gallery on the same file. The text stays: the gallery page shows it
            // without asking again, including what a save just wrote.
            state.isPreviewEditing = false
            state.textSaveError = nil
            state.textSaveConflict = nil
            return .none

        case let .previewFileResponse(.success(fileURL)):
            state.previewPhase = .loaded
            state.previewFileURL = fileURL
            return .none

        case let .previewFileResponse(.failure(error)):
            state.previewPhase = .failed(error.userMessage)
            return .none

        case let .textContentResponse(.success(content)):
            state.textPhase = .loaded
            state.textContent = content
            return .none

        case let .textContentResponse(.failure(error)):
            state.textPhase = .failed(error.userMessage)
            return .none

        case let .openInBrowserTapped(item):
            guard item.isHTML,
                  let url = FilesClient.rawFileURL(serverURL: state.serverURL, item: item) else { return .none }
            return .run { [openURL] _ in await openURL(url) }

        default:
            return reduceTextEditing(&state, action)
        }
    }

    func reduceTextEditing(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .googleDocsPointerResponse(item, result):
            switch result {
            case let .success(url):
                return .run { [openURL] _ in await openURL(url) }
            case .failure:
                // Couldn't read the stub or it had no usable link: fall back to showing
                // it in the text viewer rather than leaving the tap dead.
                state.previewItem = item
                return loadTextContent(&state, item: item)
            }

        case .textContentRetryTapped:
            guard let item = state.previewItem else { return .none }
            return loadTextContent(&state, item: item)

        case let .textSaveTapped(newContent):
            guard let item = state.previewItem, state.actions(for: item).canEditText else { return .none }
            return confirmTextSave(&state, newContent: newContent)

        case let .textSaveResponse(path, .success(savedContent)):
            let isStillOpen = path == state.previewItem?.id
            state.savingTexts[path] = nil
            let now = date.now
            let size = Int64(savedContent.utf8.count)
            if isStillOpen {
                state.textContent = savedContent
                state.previewItem = state.previewItem?.changing(dateModified: now, size: size)
            }
            if let saved = state.items[id: path] {
                state.items[id: path] = saved.changing(dateModified: now, size: size)
            }
            return .none

        default:
            return reduceTextSaveConflict(&state, action)
        }
    }

    func reduceTextSaveConflict(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .textSaveResponse(path, .failure(error)):
            let isStillOpen = path == state.previewItem?.id
            let pendingText = state.savingTexts.removeValue(forKey: path)
            if isStillOpen, error == .changedOnServer {
                state.textSaveConflict = pendingText.map { State.TextSaveConflict(pendingText: $0) }
                state.textSaveError = error.userMessage
            } else if isStillOpen {
                state.textSaveError = error.userMessage
            } else {
                state.fileActionErrorMessage = error.userMessage
            }
            return .none

        case .textSaveOverwriteTapped:
            guard let content = state.textSaveConflict?.pendingText else { return .none }
            state.textSaveConflict = nil
            state.textSaveError = nil
            return confirmTextSave(&state, newContent: content)

        case .textSaveReloadTapped:
            guard let item = state.previewItem else { return .none }
            return loadTextContent(&state, item: item)

        case .textSaveConflictDismissed:
            state.textSaveConflict?.phase = .dismissed
            state.textSaveError = nil
            return .none

        default:
            return .none
        }
    }
}
