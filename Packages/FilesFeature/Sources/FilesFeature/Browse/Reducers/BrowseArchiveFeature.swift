import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import Localization

@Reducer
public struct BrowseArchiveFeature {
    public struct State: Equatable {
        var archivePasswordPrompt: BrowseFeature.ArchivePasswordPrompt?
        var fileActionProgressMessage: String?
        var inFlight: BrowseFeature.State.InFlightWork = []
        var serverURL: URL
        var canExtractPromptedArchive = false
    }

    public enum Action: Equatable, Sendable {
        case extractResponse(Result<[FileItem], FilesClientError>)
        case archivePasswordRequired(BrowseFeature.ArchivePasswordPrompt)
        case archivePasswordSubmitted(String)
        case archivePasswordCancelled
        case compressResponse(Result<FileItem, FilesClientError>)
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case extracted([FileItem])
            case compressed(FileItem)
            case failed(FilesClientError)
        }
    }

    @Dependency(\.filesClient) var filesClient

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce(reduceArchive)
    }

    func extract(
        _ state: inout State,
        operation: @escaping @Sendable (FilesClient, URL) async throws -> [FileItem]
    ) -> Effect<Action> {
        guard !state.inFlight.contains(.fileAction) else { return .none }
        state.inFlight.insert(.fileAction)
        state.fileActionProgressMessage = L10n.Browse.progressExtracting
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            try await send(.extractResponse(apiResult { try await operation(filesClient, serverURL) }))
        }
    }

    func extractZip(
        _ state: inout State,
        _ prompt: BrowseFeature.ArchivePasswordPrompt,
        password: String?
    ) -> Effect<Action> {
        guard !state.inFlight.contains(.fileAction) else { return .none }
        state.inFlight.insert(.fileAction)
        state.fileActionProgressMessage = L10n.Browse.progressExtracting
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            let result = try await apiResult {
                switch prompt.destination {
                case .newFolder: try await [filesClient.extractZip(serverURL, prompt.item, password)]
                case .currentFolder: try await filesClient.extractZipHere(serverURL, prompt.item, password)
                }
            }
            switch result {
            case .failure(.archivePasswordRequired), .failure(.archiveInvalidPassword):
                return await send(.archivePasswordRequired(prompt))
            default:
                break
            }
            await send(.extractResponse(result))
        }
    }

    func compress(_ state: inout State, items: [FileItem]) -> Effect<Action> {
        guard !state.inFlight.contains(.fileAction) else { return .none }
        state.inFlight.insert(.fileAction)
        state.fileActionProgressMessage = L10n.Browse.progressCompressing
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            try await send(.compressResponse(apiResult { try await filesClient.compressItems(serverURL, items) }))
        }
    }

    private func finish(_ state: inout State) {
        state.inFlight.remove(.fileAction)
        state.fileActionProgressMessage = nil
    }

    func reduceArchive(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case var .archivePasswordRequired(prompt):
            finish(&state)
            if let shown = state.archivePasswordPrompt, shown.item == prompt.item,
               shown.destination == prompt.destination
            {
                prompt = shown
                prompt.invalidAttempts += 1
            }
            state.archivePasswordPrompt = prompt
            return .none

        case let .archivePasswordSubmitted(password):
            guard let prompt = state.archivePasswordPrompt, !password.isEmpty, state.canExtractPromptedArchive
            else { return .none }
            return extractZip(&state, prompt, password: password)

        case .archivePasswordCancelled:
            guard !state.inFlight.contains(.fileAction) else { return .none }
            state.archivePasswordPrompt = nil
            return .none

        case let .extractResponse(.success(extracted)):
            finish(&state)
            state.archivePasswordPrompt = nil
            return .send(.delegate(.extracted(extracted)))

        case let .extractResponse(.failure(error)):
            finish(&state)
            state.archivePasswordPrompt = nil
            return .send(.delegate(.failed(error)))

        case let .compressResponse(.success(compressed)):
            finish(&state)
            return .send(.delegate(.compressed(compressed)))

        case let .compressResponse(.failure(error)):
            finish(&state)
            return .send(.delegate(.failed(error)))

        case .delegate:
            return .none
        }
    }
}

extension BrowseFeature.State {
    var archiveContext: BrowseArchiveFeature.State {
        get {
            BrowseArchiveFeature.State(
                archivePasswordPrompt: archivePasswordPrompt,
                fileActionProgressMessage: fileActionProgressMessage,
                inFlight: fileWork,
                serverURL: serverURL,
                canExtractPromptedArchive: archivePasswordPrompt.map { actions(for: $0.item).canExtract } ?? false
            )
        }
        set {
            archivePasswordPrompt = newValue.archivePasswordPrompt
            fileActionProgressMessage = newValue.fileActionProgressMessage
            applyChildWork(newValue.inFlight)
        }
    }
}
