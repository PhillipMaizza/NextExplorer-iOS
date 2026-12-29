import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import FolderPickerFeature
import Foundation
import Localization
import NXTFoundation

extension UserVolumesFeature {
    func reduceLoading(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .load:
            state.phase = .loading
            let serverURL = state.serverURL
            let id = state.userID
            let filesClient = filesClient
            return .run { send in
                try await send(.volumesResponse(apiResult {
                    try await filesClient.userVolumes(serverURL, id)
                }))
            }
            .cancellable(id: CancelID.load, cancelInFlight: true)

        case let .volumesResponse(.success(volumes)):
            state.phase = .loaded
            state.volumes = IdentifiedArrayOf.firstWins(volumes)
            return .none

        case let .volumesResponse(.failure(error)):
            state.phase = .failed(error.userMessage)
            return .send(.delegate(.failed(error.userMessage)))

        default:
            return .none
        }
    }

    func reduceVolumeSheet(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .addVolumeButtonTapped:
            state.sheet = VolumeSheetState(userID: state.userID, otherVolumes: Array(state.volumes))
            return .none

        case let .editVolumeButtonTapped(volume):
            state.sheet = VolumeSheetState(
                userID: volume.userId,
                editingVolumeID: volume.id,
                label: volume.label,
                selectedPath: volume.path,
                accessMode: volume.accessMode,
                otherVolumes: state.volumes.filter { $0.id != volume.id }
            )
            return .none

        case .volumeSheetDismissed:
            state.sheet = nil
            return .cancel(id: CancelID.browse)

        case let .volumePathSelected(path):
            state.sheet?.selectedPath = path
            if state.sheet?.label.trimmed.isEmpty == true {
                state.sheet?.label = (path as NSString).lastPathComponent
            }
            return .none

        default:
            return .none
        }
    }

    func reduceVolumeBrowse(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .volumeBrowseRetryButtonTapped:
            return .send(.volumeBrowseRequested(state.sheet?.browsePath))

        case let .volumeBrowseRequested(path):
            guard state.sheet?.isEditing == false else { return .none }
            state.sheet?.browsePath = path
            state.sheet?.browsePhase = .loading
            let serverURL = state.serverURL
            let filesClient = filesClient
            return .run { send in
                do {
                    try await send(.volumeBrowseLoaded(filesClient.browseAdminDirectories(serverURL, path)))
                } catch {
                    let message = (error as? FilesClientError)?.userMessage
                    await send(.volumeBrowseFailed(message ?? L10n.UserDetail.directoryPickerFailed))
                }
            }
            .cancellable(id: CancelID.browse, cancelInFlight: true)

        case let .volumeBrowseLoaded(listing):
            state.sheet?.listing = listing
            state.sheet?.browsePhase = .loaded
            return .none

        case let .volumeBrowseFailed(message):
            state.sheet?.browsePhase = .failed(message)
            return .none

        default:
            return .none
        }
    }

    func reduceVolumeFolder(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .volumeFolderButtonTapped:
            guard let sheet = state.sheet, !sheet.isEditing, !sheet.isSubmitting else { return .none }
            state.folderPicker = DestinationPickerFeature.State(
                serverURL: state.serverURL,
                serverFolderStartingAt: (sheet.selectedPath as NSString).deletingLastPathComponent
            )
            return .none

        case let .folderPicker(.presented(.delegate(.confirmed(path)))):
            state.folderPicker = nil
            return .send(.volumePathSelected(path))

        case .folderPicker(.presented(.delegate(.cancelled))), .volumeSheetDismissed:
            state.folderPicker = nil
            return .none

        default:
            return .none
        }
    }

    func reduceVolumeSave(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .volumeSubmitButtonTapped:
            guard let sheet = state.sheet, sheet.isSubmitEnabled else { return .none }
            state.sheet?.phase = .loading
            let serverURL = state.serverURL
            let filesClient = filesClient
            let userID = sheet.userID
            let label = sheet.label.trimmed
            let path = sheet.selectedPath.trimmed
            let mode = sheet.accessMode
            let editingID = sheet.editingVolumeID
            return .run { send in
                try await send(.volumeResponse(apiResult {
                    if let editingID {
                        return try await filesClient.updateUserVolume(serverURL, userID, editingID, label, mode)
                    }
                    return try await filesClient.addUserVolume(
                        serverURL, userID, AddUserVolumeRequest(label: label, path: path, accessMode: mode)
                    )
                }))
            }
            .cancellable(id: CancelID.save, cancelInFlight: true)

        case let .volumeResponse(.success(volume)):
            if state.sheet?.userID == volume.userId {
                state.sheet = nil
            }
            if state.userID == volume.userId {
                state.volumes[id: volume.id] = volume
            }
            return .send(.delegate(.toast(L10n.UserManagement.toastVolumeSaved)))

        case let .volumeResponse(.failure(error)):
            guard state.sheet?.isSubmitting == true else { return .none }
            state.sheet?.phase = .failed(error.userMessage)
            return .none

        default:
            return .none
        }
    }

    func reduceVolumeRemoval(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .removeVolumeButtonTapped(volume):
            state.volumeToRemove = volume
            return .none

        case .removeVolumeCancelled:
            state.volumeToRemove = nil
            return .none

        case .removeVolumeConfirmed:
            guard let volume = state.volumeToRemove else { return .none }
            state.volumeToRemove = nil
            guard state.removingVolumeIDs.insert(volume.id).inserted else { return .none }
            let serverURL = state.serverURL
            let filesClient = filesClient
            return .run { send in
                try await send(.removeVolumeResponse(volume, apiResult {
                    try await filesClient.removeUserVolume(serverURL, volume.userId, volume.id)
                    return true
                }))
            }
            .cancellable(id: CancelID.removal(volume.id))

        case let .removeVolumeResponse(volume, .success):
            state.removingVolumeIDs.remove(volume.id)
            state.volumes.remove(id: volume.id)
            return .send(.delegate(.toast(L10n.UserManagement.toastVolumeRemoved)))

        case let .removeVolumeResponse(volume, .failure(error)):
            state.removingVolumeIDs.remove(volume.id)
            guard volume.userId == state.userID else { return .none }
            return .send(.delegate(.failed(error.userMessage)))

        default:
            return .none
        }
    }
}
