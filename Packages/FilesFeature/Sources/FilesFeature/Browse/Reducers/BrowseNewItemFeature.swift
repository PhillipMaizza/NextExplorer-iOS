import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation

@Reducer
public struct BrowseNewItemFeature {
    public struct State: Equatable {
        var nameSheet: BrowseFeature.State.NameSheet?
        var newFileServerExtensions: [String] = []
        var inFlight: BrowseFeature.State.InFlightWork = []
        var serverURL: URL
        var directoryPath: String
        var creatable: Set<BrowseFeature.State.NameSheet> = []
    }

    public enum Action: Equatable, Sendable {
        case newFolderTapped
        case newFolderCancelled
        case newFolderConfirmed(String)
        case newFolderResponse(Result<FileItem, FilesClientError>)
        case newFileTapped
        case newFileCancelled
        case newFileConfirmed(String)
        case newFileExtensionsLoaded([String])
        case newFileResponse(Result<FileItem, FilesClientError>)
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case created(FileItem, opensEditor: Bool)
            case failed(FilesClientError)
        }
    }

    @Dependency(\.filesClient) var filesClient

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce(reduceNewItem)
    }

    func reduceNewItem(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .newFolderTapped:
            guard state.creatable.contains(.newFolder) else { return .none }
            state.nameSheet = .newFolder
            return .none

        case .newFolderCancelled:
            state.nameSheet[presenting: .newFolder] = false
            return .none

        case let .newFolderConfirmed(name):
            return confirmNewFolder(&state, name: name)

        case let .newFolderResponse(.success(folder)):
            state.inFlight.remove(.fileAction)
            state.nameSheet[presenting: .newFolder] = false
            return .send(.delegate(.created(folder, opensEditor: false)))

        case let .newFolderResponse(.failure(error)), let .newFileResponse(.failure(error)):
            state.inFlight.remove(.fileAction)
            return .send(.delegate(.failed(error)))

        case .newFileTapped, .newFileCancelled, .newFileConfirmed, .newFileExtensionsLoaded, .newFileResponse,
             .delegate:
            return reduceNewFile(&state, action)
        }
    }

    func reduceNewFile(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .newFileTapped:
            guard state.creatable.contains(.newFile) else { return .none }
            state.nameSheet = .newFile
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
            state.nameSheet[presenting: .newFile] = false
            return .cancel(id: state.cancelID(.newFileExtensions))

        case let .newFileExtensionsLoaded(extensions):
            state.newFileServerExtensions = extensions
            return .none

        case let .newFileConfirmed(name):
            return confirmNewFile(&state, name: name)

        case let .newFileResponse(.success(file)):
            state.inFlight.remove(.fileAction)
            state.nameSheet[presenting: .newFile] = false
            return .send(.delegate(.created(file, opensEditor: true)))

        case .newFolderTapped, .newFolderCancelled, .newFolderConfirmed, .newFolderResponse, .newFileResponse(.failure),
             .delegate:
            return .none
        }
    }

    private func confirmNewFolder(_ state: inout State, name: String) -> Effect<Action> {
        guard !state.inFlight.contains(.fileAction) else { return .none }
        let trimmedName = name.trimmed
        guard !trimmedName.isEmpty else {
            state.nameSheet[presenting: .newFolder] = false
            return .none
        }
        state.inFlight.insert(.fileAction)
        let serverURL = state.serverURL
        let directoryPath = state.directoryPath
        let filesClient = filesClient
        return .run { send in
            try await send(.newFolderResponse(apiResult {
                try await filesClient.createFolder(serverURL, directoryPath, trimmedName)
            }), animation: DSMotion.listDiff)
        }
    }

    private func confirmNewFile(_ state: inout State, name: String) -> Effect<Action> {
        guard !state.inFlight.contains(.fileAction) else { return .none }
        let trimmedName = name.trimmed
        guard
            FileNameValidation.isAcceptable(trimmed: trimmedName),
            EditableTextFiles.isEditable(name: trimmedName, serverExtensions: state.newFileServerExtensions)
        else { return .none }
        state.inFlight.insert(.fileAction)
        let serverURL = state.serverURL
        let directoryPath = state.directoryPath
        let filesClient = filesClient
        return .run { send in
            try await send(.newFileResponse(apiResult {
                try await filesClient.createFile(serverURL, directoryPath, trimmedName)
            }), animation: DSMotion.listDiff)
        }
    }
}

extension BrowseNewItemFeature.State {
    func cancelID(_ id: BrowseFeature.CancelID) -> BrowseFeature.ScreenCancelID {
        BrowseFeature.ScreenCancelID(directoryPath: directoryPath, id: id)
    }
}

extension BrowseFeature.State {
    var newItemContext: BrowseNewItemFeature.State {
        get {
            let creatable = Set([
                canCreateFolderHere ? NameSheet.newFolder : nil,
                canCreateFileHere ? NameSheet.newFile : nil,
            ].compactMap { $0 })
            return BrowseNewItemFeature.State(
                nameSheet: nameSheet,
                newFileServerExtensions: newFileServerExtensions,
                inFlight: inFlight,
                serverURL: serverURL,
                directoryPath: directoryPath,
                creatable: creatable
            )
        }
        set {
            nameSheet = newValue.nameSheet
            newFileServerExtensions = newValue.newFileServerExtensions
            inFlight = newValue.inFlight
        }
    }
}
