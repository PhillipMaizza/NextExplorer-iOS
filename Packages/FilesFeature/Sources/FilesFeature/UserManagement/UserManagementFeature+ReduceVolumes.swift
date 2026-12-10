import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Foundation
import Localization
import SwiftUI

extension UserManagementFeature {
    func reducePasswordResponseAndAddVolumeTapped(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .passwordResponse(.failure(error)):
            state.passwordSheet?.isSubmitting = false
            state.passwordSheet?.errorMessage = error.userMessage
            return .none

        case .addVolumeTapped:
            guard let id = state.detailUserID else { return .none }
            state.volumeSheet = VolumeSheetState(userID: id, otherVolumes: Array(state.volumes))
            return .none

        case let .editVolumeTapped(volume):
            state.volumeSheet = VolumeSheetState(
                userID: volume.userId,
                editingVolumeID: volume.id,
                label: volume.label,
                selectedPath: volume.path,
                accessMode: volume.accessMode,
                otherVolumes: state.volumes.filter { $0.id != volume.id }
            )
            return .none

        case .volumeSheetDismissed:
            state.volumeSheet = nil
            return .none

        case let .volumeLabelChanged(value):
            state.volumeSheet?.label = value
            return .none

        case let .volumePathSelected(path):
            state.volumeSheet?.selectedPath = path
            if state.volumeSheet?.label.trimmed.isEmpty == true {
                state.volumeSheet?.label = (path as NSString).lastPathComponent
            }
            return .none

        default:
            return reduceVolumeBrowse(&state, action)
        }
    }

    func reduceVolumeBrowse(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .volumeBrowseRequested(path):
            guard state.volumeSheet?.isEditing == false else { return .none }
            state.volumeSheet?.browsePhase = .loading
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

        case let .volumeBrowseLoaded(listing):
            state.volumeSheet?.listing = listing
            state.volumeSheet?.browsePhase = .loaded
            return .none

        case let .volumeBrowseFailed(message):
            state.volumeSheet?.browsePhase = .failed(message)
            return .none

        default:
            return reduceVolumeAccessModeChangedAndVolumeSubmitTapped(&state, action)
        }
    }

    func reduceVolumeAccessModeChangedAndVolumeSubmitTapped(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .volumeAccessModeChanged(mode):
            state.volumeSheet?.accessMode = mode
            return .none

        case .volumeSubmitTapped:
            guard let sheet = state.volumeSheet, sheet.isSubmitEnabled else { return .none }
            state.volumeSheet?.isSubmitting = true
            state.volumeSheet?.errorMessage = nil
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
            .cancellable(id: CancelID.volumeSave, cancelInFlight: true)

        case let .volumeResponse(.success(volume)):
            state.volumeSheet = nil
            state.volumes[id: volume.id] = volume
            state.toast = L10n.UserManagement.toastVolumeSaved
            return .none

        case let .volumeResponse(.failure(error)):
            state.volumeSheet?.isSubmitting = false
            state.volumeSheet?.errorMessage = error.userMessage
            return .none

        default:
            return reduceRemoveVolumeTappedAndRemoveVolumeCancelled(&state, action)
        }
    }

    func reduceRemoveVolumeTappedAndRemoveVolumeCancelled(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .removeVolumeTapped(volume):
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
            .cancellable(id: CancelID.volumeRemoval(volume.id))

        case let .removeVolumeResponse(volume, .success):
            state.removingVolumeIDs.remove(volume.id)
            state.volumes.remove(id: volume.id)
            state.toast = L10n.UserManagement.toastVolumeRemoved
            return .none

        case let .removeVolumeResponse(volume, .failure(error)):
            state.removingVolumeIDs.remove(volume.id)
            if state.detailUserID == volume.userId {
                state.detailErrorMessage = error.userMessage
            }
            return .none

        case .toastDismissed:
            state.toast = nil
            return .none

        default:
            return .none
        }
    }
}
