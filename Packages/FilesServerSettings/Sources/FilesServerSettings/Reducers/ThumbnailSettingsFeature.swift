import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation

/// An admin editing the server's thumbnail generation config via `PATCH /api/settings`.
/// Mirrors the web client's `SettingsFilesThumbnails.vue`. These settings affect every
/// client that pulls from `GET /api/thumbnails/*`, this app included. Reached from the
/// Settings admin section; non admins never get here (and the server would 403 the write).
@Reducer
public struct ThumbnailSettingsFeature {
    @ObservableState
    public struct State: Equatable {
        public let serverURL: URL
        public var form = SettingsForm(draft: ThumbnailSettings())

        public init(serverURL: URL) {
            self.serverURL = serverURL
        }

        public var isDirty: Bool {
            form.loaded != nil && form.draft != form.loaded
        }

        public var isSaveEnabled: Bool {
            isDirty && !form.isSaving
        }
    }

    public enum Action: Equatable, Sendable {
        case onAppear
        case settingsResponse(Result<SystemSettings, FilesClientError>)
        case enabledChanged(Bool)
        case sizeChanged(Int)
        case qualityChanged(Int)
        case concurrencyChanged(Int)
        case saveButtonTapped
        case saveResponse(Result<ThumbnailSettings, FilesClientError>)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case saved
        }
    }

    @Dependency(\.filesClient) var filesClient

    private enum CancelID { case load, save }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                guard !state.form.isSaving else { return .none }
                state.form.begin()
                return .loadSettings(
                    filesClient,
                    serverURL: state.serverURL,
                    cancelID: CancelID.load,
                    response: { .settingsResponse($0) }
                )

            case .settingsResponse where state.form.isSaving:
                return .none

            case let .settingsResponse(.success(settings)):
                state.form.received(settings.thumbnails, isDirty: state.isDirty)
                return .none

            case let .settingsResponse(.failure(error)):
                state.form.loadFailed(error.userMessage)
                return .none

            case let .enabledChanged(value):
                state.form.edit { $0.isEnabled = value }
                return .none

            case let .sizeChanged(value):
                state.form.edit { $0.size = value.clamped(to: ThumbnailSettings.sizeRange) }
                return .none

            case let .qualityChanged(value):
                state.form.edit { $0.quality = value.clamped(to: ThumbnailSettings.qualityRange) }
                return .none

            case let .concurrencyChanged(value):
                state.form.edit { $0.concurrency = value.clamped(to: ThumbnailSettings.concurrencyRange) }
                return .none

            case .saveButtonTapped:
                guard state.isSaveEnabled else { return .none }
                state.form.saving()
                let serverURL = state.serverURL
                let draft = state.form.draft
                let filesClient = filesClient
                return .run { send in
                    try await send(.saveResponse(apiResult {
                        try await filesClient.updateThumbnailSettings(serverURL, draft)
                    }))
                }
                .cancellable(id: CancelID.save, cancelInFlight: true)
                .merge(with: .cancel(id: CancelID.load))

            case let .saveResponse(.success(thumbnails)):
                state.form.saved(thumbnails)
                return .send(.delegate(.saved))

            case let .saveResponse(.failure(error)):
                state.form.saveFailed(error.userMessage)
                return .none

            case .delegate:
                return .none
            }
        }
    }
}

private extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
