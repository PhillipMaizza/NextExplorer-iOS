import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import Localization
import NXTFoundation

@Reducer
public struct UserVolumesFeature {
    enum CancelID: Hashable {
        case load
        case save
        case removal(String)
    }

    @ObservableState
    public struct State: Equatable {
        public let serverURL: URL
        public internal(set) var userID: User.ID
        public var volumes: IdentifiedArrayOf<UserVolume> = []
        public var phase: DataPhase = .idle
        public var volumeToRemove: UserVolume?
        public var removingVolumeIDs: Set<String> = []
        public var sheet: VolumeSheetState?

        public init(serverURL: URL, userID: User.ID) {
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
        case volumeBrowseLoaded(AdminDirectoryListing)
        case volumeBrowseFailed(String)
        case volumePathSelected(String)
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

    public init() {}

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce(reduceLoading)
        Reduce(reduceVolumeSheet)
        Reduce(reduceVolumeBrowse)
        Reduce(reduceVolumeSave)
        Reduce(reduceVolumeRemoval)
    }
}

public extension UserVolumesFeature {
    struct VolumeSheetState: Equatable, Sendable {
        public var userID: String
        public var editingVolumeID: String?
        public var label = ""
        public var selectedPath = ""
        public var accessMode: ShareAccessMode = .readwrite
        public var isSubmitting = false
        public var errorMessage: String?
        public var browsePhase: DataPhase = .idle
        public var listing: AdminDirectoryListing?
        var otherVolumes: [UserVolume] = []

        var isEditing: Bool {
            editingVolumeID != nil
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
