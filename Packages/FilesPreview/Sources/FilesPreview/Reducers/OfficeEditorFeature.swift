import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import Foundation
import Localization

@Reducer
public struct OfficeEditorFeature {
    @ObservableState
    public struct State: Equatable, Sendable {
        public let item: FileItem
        let serverURL: URL
        var theme: OfficeEditorTheme = .light
        var session = Session.idle
        var saveState: SaveState = .saved

        public init(item: FileItem, serverURL: URL) {
            self.item = item
            self.serverURL = serverURL
        }

        var launch: OfficeLaunch? {
            switch session {
            case let .open(launch): launch
            case let .closing(launch): launch
            case .idle, .opening, .failed: nil
            }
        }

        public var isClosing: Bool {
            switch session {
            case .closing: true
            case .idle, .opening, .open, .failed: false
            }
        }

        public var sessionID: String? {
            launch?.sessionID
        }

        var isViewOnly: Bool {
            launch.map { !$0.canEdit } ?? false
        }
    }

    enum Session: Equatable, Sendable {
        case idle
        case opening
        case open(OfficeLaunch)
        case failed(String)
        case closing(OfficeLaunch?)
    }

    enum SaveState: Equatable, Sendable {
        case saved
        case saving
        case failed
    }

    public enum EditorEvent: Equatable, Sendable {
        case ready
        case documentStateChanged(isModified: Bool)
        case outdatedVersion
        case requestClose
        case failed
    }

    public enum Action: Equatable, Sendable {
        case task(OfficeEditorTheme)
        case launchResponse(Result<OfficeLaunch, FilesClientError>)
        case editor(EditorEvent)
        case autoSaveResponse(Result<Bool, FilesClientError>)
        case retryButtonTapped
        case closeButtonTapped
        case backgrounded
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case closed
            case unavailableOffline
        }
    }

    enum CancelID {
        case launch
        case heartbeat
        case autoSave
    }

    enum Timing {
        static let heartbeat: Duration = .seconds(60)
        static let autoSave: Duration = .milliseconds(1200)
        static let closeFlush: Duration = .milliseconds(450)
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.continuousClock) var clock

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .task(theme):
                guard state.session == .idle else { return .none }
                state.theme = theme
                return open(&state)

            case .retryButtonTapped:
                return open(&state)

            case let .launchResponse(.success(launch)):
                state.session = .open(launch)
                state.saveState = .saved
                return .none

            case .launchResponse(.failure(.offline)):
                return .send(.delegate(.unavailableOffline))

            case let .launchResponse(.failure(error)):
                state.session = .failed(error.userMessage)
                return .none

            case .editor(.ready):
                guard !state.isClosing, let sessionID = state.sessionID else { return .none }
                return heartbeat(state, sessionID: sessionID)

            case let .editor(.documentStateChanged(isModified)):
                guard !state.isClosing, let sessionID = state.sessionID else { return .none }
                guard !isModified else {
                    state.saveState = .saving
                    FileUndoEntry.forgetCreation(of: state.item.id)
                    return .cancel(id: CancelID.autoSave)
                }
                return autoSave(state, sessionID: sessionID)

            case let .autoSaveResponse(result):
                state.saveState = (try? result.get()) == nil ? .failed : .saved
                return .none

            case .editor(.outdatedVersion):
                guard !state.isClosing else { return .none }
                return .merge(stopEditing(state), open(&state))

            case .editor(.failed):
                guard !state.isClosing else { return .none }
                let stop = stopEditing(state)
                state.session = .failed(L10n.Error.network)
                return stop

            case .editor(.requestClose), .closeButtonTapped:
                guard !state.isClosing else { return .none }
                state.session = .closing(state.launch)
                let stops: Effect<Action> = .merge(
                    .cancel(id: CancelID.launch),
                    .cancel(id: CancelID.heartbeat),
                    .cancel(id: CancelID.autoSave)
                )
                guard let sessionID = state.sessionID else {
                    return .concatenate(stops, .send(.delegate(.closed)))
                }
                return .concatenate(stops, close(state, sessionID: sessionID))

            case .backgrounded:
                guard !state.isClosing, let sessionID = state.sessionID else { return .none }
                let serverURL = state.serverURL
                let path = state.item.id
                let filesClient = filesClient
                return .run { _ in
                    try? await filesClient.forceSaveOfficeDocument(serverURL, path, sessionID, .auto)
                }

            case .delegate:
                return .none
            }
        }
    }

    private func stopEditing(_ state: State) -> Effect<Action> {
        .merge(
            .cancel(id: CancelID.heartbeat),
            .cancel(id: CancelID.autoSave),
            state.sessionID.map { endSession(state, sessionID: $0) } ?? .none
        )
    }

    private func open(_ state: inout State) -> Effect<Action> {
        state.session = .opening
        state.saveState = .saved
        let serverURL = state.serverURL
        let path = state.item.id
        let theme = state.theme
        let filesClient = filesClient
        return .run { send in
            try await send(.launchResponse(apiResult {
                try await filesClient.openOfficeDocument(serverURL, path, .edit, theme)
            }))
        }
        .cancellable(id: CancelID.launch, cancelInFlight: true)
    }

    private func heartbeat(_ state: State, sessionID: String) -> Effect<Action> {
        let serverURL = state.serverURL
        let path = state.item.id
        let filesClient = filesClient
        let clock = clock
        return .run { _ in
            while !Task.isCancelled {
                try? await filesClient.heartbeatOfficeSession(serverURL, path, sessionID)
                try await clock.sleep(for: Timing.heartbeat)
            }
        }
        .cancellable(id: CancelID.heartbeat, cancelInFlight: true)
    }

    private func autoSave(_ state: State, sessionID: String) -> Effect<Action> {
        let serverURL = state.serverURL
        let path = state.item.id
        let filesClient = filesClient
        let clock = clock
        return .run { send in
            try await clock.sleep(for: Timing.autoSave)
            try await send(.autoSaveResponse(apiResult {
                try await filesClient.forceSaveOfficeDocument(serverURL, path, sessionID, .auto)
                return true
            }))
        }
        .cancellable(id: CancelID.autoSave, cancelInFlight: true)
    }

    private func endSession(_ state: State, sessionID: String) -> Effect<Action> {
        let serverURL = state.serverURL
        let path = state.item.id
        let filesClient = filesClient
        return .run { _ in
            try? await filesClient.endOfficeSession(serverURL, path, sessionID)
        }
    }

    private func close(_ state: State, sessionID: String) -> Effect<Action> {
        let serverURL = state.serverURL
        let path = state.item.id
        let filesClient = filesClient
        let clock = clock
        return .run { send in
            try? await filesClient.forceSaveOfficeDocument(serverURL, path, sessionID, .close)
            try? await clock.sleep(for: Timing.closeFlush)
            try? await filesClient.endOfficeSession(serverURL, path, sessionID)
            await send(.delegate(.closed))
        }
    }
}
