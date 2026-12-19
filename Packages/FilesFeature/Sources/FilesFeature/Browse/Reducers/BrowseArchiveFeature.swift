import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import Localization

@Reducer
public struct BrowseArchiveFeature {
    public struct State: Equatable, Sendable {
        var archivePasswordPrompt: BrowseFeature.ArchivePasswordPrompt?
        var fileActionProgressMessage: String?
        var closedProgressMessage: String?
        var inFlight: BrowseFeature.State.InFlightWork = []
        var serverURL: URL
    }

    public enum Extraction: Equatable, Sendable {
        case entries(FileItem, [String])
        case zip(BrowseFeature.ArchivePasswordPrompt)
    }

    public enum Action: Equatable, Sendable {
        case extractRequested(Extraction, screenWork: BrowseFeature.State.InFlightWork)
        case compressRequested([FileItem], screenWork: BrowseFeature.State.InFlightWork)
        case extractResponse(Result<[FileItem], FilesClientError>)
        case archivePasswordRequired(BrowseFeature.ArchivePasswordPrompt)
        case archivePasswordSubmitted(String, canExtract: Bool, screenWork: BrowseFeature.State.InFlightWork)
        case archivePasswordCancelled(screenWork: BrowseFeature.State.InFlightWork)
        case compressResponse(Result<FileItem, FilesClientError>)
        case progressCardCloseButtonTapped
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case extracted([FileItem])
            case compressed(FileItem)
            case failed(FilesClientError)
        }
    }

    @Dependency(\.filesClient) var filesClient

    public var body: some ReducerOf<Self> {
        Reduce(reduceArchive)
    }

    func extractEntries(
        _ state: inout State,
        _ item: FileItem,
        _ entryPaths: [String],
        claim: BrowseFeature.State.InFlightWork
    ) -> Effect<Action> {
        guard !claim.isEmpty else { return .none }
        state.inFlight.formUnion(claim)
        state.fileActionProgressMessage = L10n.Browse.progressExtracting
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            try await send(.extractResponse(apiResult {
                try await filesClient.extractArchiveEntries(serverURL, item, entryPaths)
            }))
        }
    }

    func extractZip(
        _ state: inout State,
        _ prompt: BrowseFeature.ArchivePasswordPrompt,
        password: String?,
        claim: BrowseFeature.State.InFlightWork
    ) -> Effect<Action> {
        guard !claim.isEmpty else { return .none }
        state.inFlight.formUnion(claim)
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

    func compress(
        _ state: inout State,
        items: [FileItem],
        claim: BrowseFeature.State.InFlightWork
    ) -> Effect<Action> {
        guard !claim.isEmpty else { return .none }
        state.inFlight.formUnion(claim)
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
        state.closedProgressMessage = nil
    }

    func reduceArchive(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .extractRequested(.entries(item, entryPaths), _):
            extractEntries(&state, item, entryPaths, claim: state.claim(for: action))

        case let .extractRequested(.zip(prompt), _):
            extractZip(&state, prompt, password: nil, claim: state.claim(for: action))

        case let .compressRequested(items, _):
            compress(&state, items: items, claim: state.claim(for: action))

        case .archivePasswordRequired, .archivePasswordSubmitted, .archivePasswordCancelled, .extractResponse,
             .compressResponse, .progressCardCloseButtonTapped, .delegate:
            reduceOutcome(&state, action)
        }
    }

    func reduceOutcome(_ state: inout State, _ action: Action) -> Effect<Action> {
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

        case let .archivePasswordSubmitted(password, _, _):
            guard let prompt = state.archivePasswordPrompt else { return .none }
            return extractZip(&state, prompt, password: password, claim: state.claim(for: action))

        case let .archivePasswordCancelled(screenWork):
            guard !screenWork.contains(.fileAction) else { return .none }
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

        case .progressCardCloseButtonTapped:
            state.closedProgressMessage = state.fileActionProgressMessage
            return .none

        case .extractRequested, .compressRequested, .delegate:
            return .none
        }
    }
}

extension BrowseArchiveFeature.State {
    func claim(for action: BrowseArchiveFeature.Action) -> BrowseFeature.State.InFlightWork {
        switch action {
        case let .extractRequested(_, screenWork), let .compressRequested(_, screenWork):
            screenWork.contains(.fileAction) ? [] : .fileAction
        case let .archivePasswordSubmitted(password, canExtract, screenWork):
            archivePasswordPrompt == nil || password.isEmpty || !canExtract || screenWork.contains(.fileAction)
                ? []
                : .fileAction
        case .archivePasswordRequired, .archivePasswordCancelled, .extractResponse, .compressResponse,
             .progressCardCloseButtonTapped, .delegate:
            []
        }
    }
}
