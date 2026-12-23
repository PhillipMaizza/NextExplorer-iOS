import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSettings
import Foundation

@Reducer
public struct PinnedRenameFeature {
    @ObservableState
    public struct State: Equatable {
        var target: OfflinePinnedRoot?
        var phase: DataPhase = .idle
        var serverURL: URL?

        init(serverURL: URL? = nil) {
            self.serverURL = serverURL
        }
    }

    public enum Action: BindableAction, Equatable, Sendable {
        case binding(BindingAction<State>)
        case renameButtonTapped(OfflinePinnedRoot)
        case renameCancelled
        case renameConfirmed(String)
        case renameResponse(Result<Renamed, FilesClientError>)
        case delegate(Delegate)

        public struct Renamed: Equatable, Sendable {
            let from: String
            let item: FileItem
        }

        public enum Delegate: Equatable, Sendable {
            case renamed(from: String, to: FileItem)
            case failed(String)
        }
    }

    @Dependency(\.filesClient) var filesClient

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding:
                return .none

            case let .renameButtonTapped(root):
                state.target = root
                state.phase = .idle
                return .none

            case .renameCancelled:
                state.target = nil
                state.phase = .idle
                return .none

            case let .renameConfirmed(newName):
                guard let target = state.target, let serverURL = state.serverURL else { return .none }
                let name = newName.trimmed
                guard !name.isEmpty, name != (target.path as NSString).lastPathComponent else {
                    state.target = nil
                    return .none
                }
                state.phase = .loading
                let item = OfflineDownloadsFeature.fileItem(from: target)
                let filesClient = filesClient
                return .run { send in
                    try await send(.renameResponse(
                        apiResult {
                            try await Action.Renamed(
                                from: target.path,
                                item: filesClient.renameItem(serverURL, item, name)
                            )
                        }
                    ))
                }

            case let .renameResponse(.success(renamed)):
                state.target = nil
                state.phase = .idle
                return .send(.delegate(.renamed(from: renamed.from, to: renamed.item)))

            case let .renameResponse(.failure(error)):
                guard error.isNotFound else {
                    state.phase = .failed(error.userMessage)
                    return .none
                }
                state.target = nil
                state.phase = .idle
                return .send(.delegate(.failed(error.userMessage)))

            case .delegate:
                return .none
            }
        }
    }
}
