import ComposableArchitecture
import DesignSystem
import FilesSupport
import FolderPickerFeature
import Foundation
import Localization
import PhotosUI
import SwiftUI

/// The sheet shown after files are picked, before they're queued: the file list, the
/// destination folder (tap to push the folder picker), the total size, and the Upload button.
/// It never uploads: confirming hands `(files, destination)` up to `BrowseFeature`.
///
/// The sheet is presented *immediately* on pick and fills in as files are materialized by
/// `UploadStagingClient` (copied out of the picker, photos read into memory). Staging runs as
/// a cancellable effect owned here, so dismissing the sheet stops it and `BrowseFeature`
/// discards whatever already landed.
@Reducer
public struct UploadReviewFeature {
    /// One pick's worth of raw picker output, before it's been copied anywhere.
    public enum PickSource: Equatable, Sendable {
        case documents([URL])
        case photos([PhotosPickerItem])
        case camera(URL)

        public var count: Int {
            switch self {
            case let .documents(urls): urls.count
            case let .photos(items): items.count
            case .camera: 1
            }
        }
    }

    public enum StagingPhase: Equatable, Sendable, CaseIterable {
        case idle
        case failed
    }

    public enum Picker: Equatable, Hashable, Sendable {
        case files
        case photos
        case camera
        case cameraDenied
        case cameraRequested
    }

    @ObservableState
    public struct State: Equatable, Sendable {
        var serverURL: URL
        public var files: IdentifiedArrayOf<PickedFile>
        /// Files still being copied out of the picker. `files` grows as each lands.
        public var preparingCount: Int
        /// `true` when the last staging batch produced nothing and there's nothing else
        /// pending: the sheet stays open showing an error rather than vanishing.
        public var staging = StagingPhase.idle
        /// How many picked items failed to copy out of the picker across this session. Surfaced
        /// as a warning so the user knows fewer files arrived than they selected.
        public var skippedCount = 0
        /// `""` means no folder chosen yet (the pick started at the root): Upload stays
        /// disabled until the user picks one.
        public var destination: String
        /// Drives the "Discard upload?" confirmation: raised when the user tries to close the
        /// sheet while it still holds staged files.
        public var isConfirmingCancel = false
        public var picker: Picker?
        public var previewedFileID: PickedFile.ID?
        var renamingFileID: PickedFile.ID?

        public var renamingFile: PickedFile? {
            get { renamingFileID.flatMap { files[id: $0] } }
            set { renamingFileID = newValue?.id }
        }

        @Presents public var folderPicker: DestinationPickerFeature.State?

        public init(serverURL: URL, files: [PickedFile] = [], startingDestination: String, preparingCount: Int = 0) {
            self.serverURL = serverURL
            self.files = IdentifiedArray(uniqueElements: files)
            destination = startingDestination
            self.preparingCount = preparingCount
        }

        public var isEmpty: Bool {
            totalCount == 0
        }

        public var countSummary: String {
            isPreparing
                ? L10n.Uploads.reviewReady(files.count, totalCount)
                : L10n.Browse.fileCount(files.count)
        }

        public var isShowingStagingFailure: Bool {
            staging == .failed && files.isEmpty
        }

        public var isPreparing: Bool {
            preparingCount > 0
        }

        /// Total files the sheet is about, including ones still being prepared.
        var totalCount: Int {
            files.count + preparingCount
        }

        public var totalSize: Int64 {
            files.reduce(0) { $0 + $1.size }
        }

        public var duplicateFileIDs: Set<PickedFile.ID> {
            let counts = Dictionary(grouping: files, by: \.fileName).filter { $0.value.count > 1 }
            return Set(counts.values.flatMap { $0.map(\.id) })
        }

        public var canUpload: Bool {
            !isPreparing && !files.isEmpty && !destination.isEmpty && duplicateFileIDs.isEmpty
        }

        public var hasDestination: Bool {
            !destination.isEmpty
        }

        public var title: String {
            if isEmpty { return L10n.Uploads.reviewNothing }
            return totalCount == 1 ? L10n.Uploads.reviewTitleOne : L10n.Uploads.reviewTitleMany(totalCount)
        }

        /// `http` server: reachable only where the box is (typically the user's LAN), so an
        /// upload started away from that network just fails. The plaintext security angle is
        /// already covered on the login screen; this is the "won't work from the coffee shop" heads up.
        public var isServerConnectionInsecure: Bool {
            serverURL.scheme?.lowercased() == "http"
        }
    }

    public enum Action: Equatable, Sendable {
        /// Begin (or add to) staging for one pick. Bumps `preparingCount`, then streams each
        /// copied file back as `filePrepared`.
        case stage(PickSource)
        case filePrepared(PickedFile)
        /// One `stage` batch drained: `requested` items asked for, `staged` actually copied.
        case stagingBatchFinished(requested: Int, staged: Int)
        case pickerChanged(Picker?)
        case previewChanged(PickedFile.ID?)
        case pathButtonTapped
        case folderPicker(PresentationAction<DestinationPickerFeature.Action>)
        case removeFileButtonTapped(id: PickedFile.ID)
        case renameChanged(PickedFile?)
        case renameConfirmed(String)
        case uploadButtonTapped
        case cancelButtonTapped
        case confirmCancelButtonTapped
        case cancelConfirmationDismissed
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case confirmed(files: [PickedFile], destination: String)
            case cancelled
        }
    }

    @Dependency(\.uploadStaging) var uploadStaging
    @Dependency(\.cameraAccess) var cameraAccess
    private enum CancelID { case staging }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .stage(source):
                let requested = source.count
                guard requested > 0 else { return .none }
                state.staging = .idle
                state.preparingCount += requested
                let uploadStaging = uploadStaging
                return .run { send in
                    var staged = 0
                    switch source {
                    case let .documents(urls):
                        for await file in uploadStaging.stageDocuments(urls) {
                            staged += 1
                            await send(.filePrepared(file), animation: DSMotion.listDiff)
                        }
                    case let .photos(items):
                        for await file in uploadStaging.stagePhotos(items) {
                            staged += 1
                            await send(.filePrepared(file), animation: DSMotion.listDiff)
                        }
                    case let .camera(url):
                        if let file = await uploadStaging.stageCameraCapture(url) {
                            staged += 1
                            await send(.filePrepared(file), animation: DSMotion.listDiff)
                        }
                    }
                    await send(.stagingBatchFinished(requested: requested, staged: staged))
                }
                .cancellable(id: CancelID.staging)

            case let .filePrepared(file):
                state.files.append(file)
                state.folderPicker?.items.append(file.pickerItem)
                state.preparingCount = max(0, state.preparingCount - 1)
                state.staging = .idle
                return .none

            case let .stagingBatchFinished(requested, staged):
                // Items that failed to stage never arrive as `filePrepared`; drop them here.
                state.skippedCount += max(0, requested - staged)
                state.preparingCount = max(0, state.preparingCount - max(0, requested - staged))
                guard state.files.isEmpty, state.preparingCount == 0 else { return .none }
                if staged == 0, requested > 0 {
                    state.staging = .failed
                    return .none
                }
                return .send(.delegate(.cancelled))

            case .pickerChanged(.cameraRequested):
                return .run { [cameraAccess] send in
                    await send(.pickerChanged(cameraAccess.resolvedUploadPicker()))
                }

            case let .pickerChanged(picker):
                state.picker = picker
                return .none

            case let .previewChanged(id):
                state.previewedFileID = id
                return .none

            case .pathButtonTapped:
                state.folderPicker = DestinationPickerFeature.State(
                    serverURL: state.serverURL,
                    uploadStartingAt: state.destination,
                    files: state.files.map(\.pickerItem)
                )
                return .none

            case let .folderPicker(.presented(.delegate(.confirmed(destination)))):
                state.destination = destination
                return .send(.folderPicker(.dismiss))

            case .folderPicker(.presented(.delegate(.cancelled))):
                return .send(.folderPicker(.dismiss))

            case .folderPicker:
                return .none

            case let .removeFileButtonTapped(id):
                let removed = state.files[id: id]?.fileURL
                state.files.remove(id: id)
                let uploadStaging = uploadStaging
                let discardEffect: Effect<Action> = removed.map { url in
                    .run { _ in await uploadStaging.discard([url]) }
                } ?? .none
                if state.files.isEmpty, !state.isPreparing {
                    return .merge(discardEffect, .send(.delegate(.cancelled)))
                }
                return discardEffect

            case let .renameChanged(file):
                state.renamingFile = file
                return .none

            case let .renameConfirmed(name):
                let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                if let id = state.renamingFileID, !trimmed.isEmpty,
                   !state.files.contains(where: { $0.id != id && $0.fileName == trimmed })
                {
                    state.files[id: id]?.fileName = trimmed
                }
                state.renamingFileID = nil
                return .none

            case .uploadButtonTapped:
                guard state.canUpload else { return .none }
                return .send(.delegate(.confirmed(files: Array(state.files), destination: state.destination)))

            case .cancelButtonTapped:
                guard state.files.isEmpty, !state.isPreparing else {
                    state.isConfirmingCancel = true
                    return .none
                }
                return .send(.delegate(.cancelled))

            case .confirmCancelButtonTapped:
                state.isConfirmingCancel = false
                return .send(.delegate(.cancelled))

            case .cancelConfirmationDismissed:
                state.isConfirmingCancel = false
                return .none

            case .delegate:
                return .none
            }
        }
        .ifLet(\.$folderPicker, action: \.folderPicker) {
            DestinationPickerFeature()
        }
    }
}
