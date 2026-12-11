import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import ShareUploads

@Reducer
public struct BrowseUploadsFeature {
    public struct State: Equatable {
        @PresentationState var uploadReview: UploadReviewFeature.State?
        var serverURL: URL
        var directoryPath: String
        var access: FileAccess?
        var hasPreview: Bool
    }

    public enum Action: Equatable, Sendable {
        case uploadSourcePicked(UploadReviewFeature.PickSource)
        case filesDropped([URL])
        case filesDroppedOnFolder([URL], folder: FileItem)
        case receiveSharedFiles([URL])
        case reviewSharedFiles([URL], startingAt: String?)
        case directUploadStaged([PickedFile], destination: String, requested: Int)
        case uploadReview(PresentationAction<UploadReviewFeature.Action>)
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case uploadRequested([PendingUpload])
            case stagingFailed
            case closePreviewFirst([URL], startingAt: String?)
        }
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.uploadStaging) var uploadStaging
    @Dependency(\.uploadDefaults) var uploadDefaults

    public init() {}

    static var shouldUploadDirectlyIntoFolder: Bool {
        !Device.isPhone
    }

    public var body: some ReducerOf<Self> {
        Reduce(reduceUploads)
            .ifLet(\.$uploadReview, action: \.uploadReview) {
                UploadReviewFeature()
            }
    }

    func reduceUploads(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .uploadSourcePicked(source):
            guard source.count > 0 else { return .none }
            if Self.shouldUploadDirectlyIntoFolder, case let .documents(urls) = source, !state.directoryPath.isEmpty {
                return stageDirectUpload(urls, destination: state.directoryPath)
            }
            return openUploadReview(source, state: &state)

        case let .filesDropped(urls):
            guard !urls.isEmpty else { return .none }
            return Self.shouldUploadDirectlyIntoFolder
                ? stageDirectUpload(urls, destination: state.directoryPath)
                : openUploadReview(.documents(urls), state: &state)

        case let .filesDroppedOnFolder(urls, folder):
            guard folder.isDirectory, !urls.isEmpty, state.access?.canUpload ?? false else {
                return BrowseDropHandler.discardStagedFiles(urls)
            }
            return stageDirectUpload(urls, destination: folder.id)

        case let .directUploadStaged(files, destination, _):
            guard !files.isEmpty else { return .send(.delegate(.stagingFailed)) }
            return requestUploads(files, destination: destination, serverURL: state.serverURL)

        default:
            return reduceSharedFiles(&state, action)
        }
    }

    func reduceSharedFiles(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .receiveSharedFiles(urls):
            guard !urls.isEmpty else { return .none }
            let defaults = uploadDefaults.loadActive()
            if let folder = defaults.directFolder {
                return stageDirectUpload(urls, destination: folder)
            }
            if state.uploadReview != nil {
                return .send(.uploadReview(.presented(.stage(.documents(urls)))))
            }
            guard !state.hasPreview else {
                return .send(.delegate(.closePreviewFirst(urls, startingAt: defaults.folderPath)))
            }
            return .send(.reviewSharedFiles(urls, startingAt: defaults.folderPath))

        case let .reviewSharedFiles(urls, startingAt):
            return openUploadReview(.documents(urls), startingAt: startingAt, state: &state)

        case let .uploadReview(.presented(.delegate(.confirmed(files, destination)))):
            state.uploadReview = nil
            guard !files.isEmpty, !destination.isEmpty else { return .none }
            return requestUploads(Array(files), destination: destination, serverURL: state.serverURL)

        case .uploadReview(.presented(.delegate(.cancelled))):
            let staged = state.uploadReview?.files.map(\.fileURL) ?? []
            state.uploadReview = nil
            guard !staged.isEmpty else { return .none }
            let uploadStaging = uploadStaging
            return .run { _ in await uploadStaging.discard(staged) }

        case .uploadSourcePicked, .filesDropped, .filesDroppedOnFolder, .directUploadStaged, .uploadReview, .delegate:
            return .none
        }
    }

    func openUploadReview(
        _ source: UploadReviewFeature.PickSource,
        startingAt folder: String? = nil,
        state: inout State
    ) -> Effect<Action> {
        state.uploadReview = UploadReviewFeature.State(
            serverURL: state.serverURL,
            startingDestination: folder.flatMap { $0.isEmpty ? nil : $0 } ?? state.directoryPath
        )
        return .send(.uploadReview(.presented(.stage(source))))
    }

    func stageDirectUpload(_ urls: [URL], destination: String) -> Effect<Action> {
        let uploadStaging = uploadStaging
        return .run { send in
            var staged: [PickedFile] = []
            for await file in uploadStaging.stageDocuments(urls) {
                staged.append(file)
            }
            await send(.directUploadStaged(staged, destination: destination, requested: urls.count))
        }
    }

    func requestUploads(_ files: [PickedFile], destination: String, serverURL: URL) -> Effect<Action> {
        let folders = Set(files.compactMap { UploadedFolder.root(of: $0.fileName) })
        guard !folders.isEmpty else {
            return .send(.delegate(.uploadRequested(UploadedFolder.pending(files, destination: destination))))
        }
        let filesClient = filesClient
        return .run { send in
            var reserved: [String: String] = [:]
            for folder in folders.sorted() {
                reserved[folder] = await (try? filesClient.reserveFolderUpload(serverURL, destination, folder)) ??
                    folder
            }
            let renamed = files.map { UploadedFolder.renamed($0, reserved: reserved) }
            await send(.delegate(.uploadRequested(UploadedFolder.pending(renamed, destination: destination))))
        }
    }
}

extension BrowseFeature.State {
    var uploadsContext: BrowseUploadsFeature.State {
        get {
            BrowseUploadsFeature.State(
                uploadReview: uploadReview,
                serverURL: serverURL,
                directoryPath: directoryPath,
                access: access,
                hasPreview: previewItem != nil
            )
        }
        set { uploadReview = newValue.uploadReview }
    }
}
