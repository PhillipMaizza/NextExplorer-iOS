import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Foundation
import NXTFoundation
import NXTSwiftUI

@Reducer
public struct BrowseNewItemFeature {
    @ObservableState
    public struct State: Equatable, Sendable, BrowseScreenScoped {
        var nameSheet: BrowseFeature.State.NameSheet?
        var newFileServerExtensions: [String] = []
        var phase = DataPhase.idle
        let serverURL: URL
        let directoryPath: String

        var isCreating: Bool {
            phase == .loading
        }
    }

    public enum Action: Equatable, Sendable {
        case newFolderSheetRequested
        case newFolderCancelled
        case createFolder(String, screenWork: BrowseFeature.State.InFlightWork)
        case newFolderResponse(Result<FileItem, FilesClientError>)
        case newFileSheetRequested
        case newFileCancelled
        case createFile(String, screenWork: BrowseFeature.State.InFlightWork)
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

    public var body: some ReducerOf<Self> {
        Reduce(reduceNewItem)
    }

    func reduceNewItem(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .newFolderSheetRequested:
            state.nameSheet = .newFolder
            return .none

        case .newFolderCancelled:
            state.nameSheet[presenting: .newFolder] = false
            return .none

        case let .createFolder(name, screenWork):
            guard !screenWork.contains(.fileAction) else { return .none }
            guard !state.claim(for: action).isEmpty else {
                state.nameSheet[presenting: .newFolder] = false
                return .none
            }
            return confirmNewFolder(&state, name: name)

        case let .newFolderResponse(.success(folder)):
            state.phase = .idle
            state.nameSheet[presenting: .newFolder] = false
            return .send(.delegate(.created(folder, opensEditor: false)))

        case let .newFolderResponse(.failure(error)), let .newFileResponse(.failure(error)):
            state.phase = .idle
            return .send(.delegate(.failed(error)))

        case .newFileSheetRequested, .newFileCancelled, .createFile, .newFileExtensionsLoaded, .newFileResponse,
             .delegate:
            return reduceNewFile(&state, action)
        }
    }

    func reduceNewFile(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .newFileSheetRequested:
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

        case let .createFile(name, _):
            return state.claim(for: action).isEmpty ? .none : confirmNewFile(&state, name: name)

        case let .newFileResponse(.success(file)):
            state.phase = .idle
            state.nameSheet[presenting: .newFile] = false
            return .send(.delegate(.created(file, opensEditor: true)))

        case .newFolderSheetRequested, .newFolderCancelled, .createFolder, .newFolderResponse,
             .newFileResponse(.failure),
             .delegate:
            return .none
        }
    }

    private func confirmNewFolder(_ state: inout State, name: String) -> Effect<Action> {
        let trimmedName = name.trimmed
        state.phase = .loading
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
        let trimmedName = name.trimmed
        state.phase = .loading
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
    func claim(for action: BrowseNewItemFeature.Action) -> BrowseFeature.State.InFlightWork {
        switch action {
        case let .createFolder(name, screenWork):
            screenWork.contains(.fileAction) || name.trimmed.isEmpty ? [] : .fileAction
        case let .createFile(name, screenWork):
            screenWork.contains(.fileAction)
                || !FileNameValidation.isAcceptable(trimmed: name.trimmed)
                || !EditableTextFiles.isEditable(name: name.trimmed, serverExtensions: newFileServerExtensions)
                ? []
                : .fileAction
        case .newFolderSheetRequested, .newFolderCancelled, .newFolderResponse, .newFileSheetRequested,
             .newFileCancelled, .newFileExtensionsLoaded, .newFileResponse, .delegate:
            []
        }
    }
}
