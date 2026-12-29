import ComposableArchitecture
import CoreModels
import FilesClient
import FolderPickerFeature
import Foundation
import Localization
import NXTFoundation

@Reducer
public struct UserVolumesFeature {
    enum CancelID: Hashable {
        case load
        case save
        case browse
        case removal(String)
    }

    @ObservableState
    public struct State: Equatable {
        let serverURL: URL
        var userID: User.ID
        var volumes: IdentifiedArrayOf<UserVolume> = []
        var phase: DataPhase = .idle
        var volumeToRemove: UserVolume?
        var removingVolumeIDs: Set<String> = []
        var sheet: VolumeSheetState?
        @Presents var folderPicker: DestinationPickerFeature.State?

        init(serverURL: URL, userID: User.ID) {
            self.serverURL = serverURL
            self.userID = userID
        }
    }

    public enum Action: BindableAction, Equatable, Sendable {
        case binding(BindingAction<State>)
        case delegate(Delegate)
        case load
        case volumesResponse(Result<[UserVolume], FilesClientError>)
        case addVolumeButtonTapped
        case editVolumeButtonTapped(UserVolume)
        case volumeSheetDismissed
        case volumeBrowseRequested(String?)
        case volumeBrowseRetryButtonTapped
        case volumeBrowseLoaded(AdminDirectoryListing)
        case volumeBrowseFailed(String)
        case volumePathSelected(String)
        case volumeFolderButtonTapped
        case folderPicker(PresentationAction<DestinationPickerFeature.Action>)
        case volumeSubmitButtonTapped
        case volumeResponse(Result<UserVolume, FilesClientError>)
        case removeVolumeButtonTapped(UserVolume)
        case removeVolumeConfirmed
        case removeVolumeCancelled
        case removeVolumeResponse(UserVolume, Result<Bool, FilesClientError>)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case toast(String)
            case failed(String)
        }
    }

    @Dependency(\.filesClient) var filesClient

    init() {}

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce(reduceLoading)
        Reduce(reduceVolumeSheet)
        Reduce(reduceVolumeBrowse)
        Reduce(reduceVolumeFolder)
            .ifLet(\.$folderPicker, action: \.folderPicker) { DestinationPickerFeature() }
        Reduce(reduceVolumeSave)
        Reduce(reduceVolumeRemoval)
    }
}

extension UserVolumesFeature {
    struct VolumeSheetState: Equatable, Sendable {
        var userID: String
        var editingVolumeID: String?
        var label = ""
        var selectedPath = ""
        var accessMode: ShareAccessMode = .readwrite
        var phase = DataPhase.idle
        var browsePhase: DataPhase = .idle
        var browsePath: String?
        var listing: AdminDirectoryListing?
        var otherVolumes: [UserVolume] = []

        var isEditing: Bool {
            editingVolumeID != nil
        }

        var isSubmitting: Bool {
            phase == .loading
        }

        var errorMessage: String? {
            phase.errorMessage
        }

        var isSubmitEnabled: Bool {
            !label.trimmed.isEmpty && !selectedPath.trimmed.isEmpty && !isSubmitting && labelError == nil
                && pathError == nil
        }

        var labelError: String? {
            if ReservedVolumeLabel.contains(label) {
                return L10n.UserDetail.volumeErrorReservedLabel(label.trimmed)
            }
            return otherVolumes.contains { $0.label == label.trimmed } ? L10n.UserDetail.volumeErrorLabelTaken : nil
        }

        var pathError: String? {
            guard !isEditing, !selectedPath.trimmed.isEmpty else { return nil }
            let path = URL(fileURLWithPath: selectedPath).standardizedFileURL.path
            return otherVolumes.contains { $0.path == path } ? L10n.UserDetail.volumeErrorPathTaken : nil
        }
    }
}
