import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation

/// An admin editing how uploads are chunked via `PATCH /api/settings`. Mirrors the web client's
/// `SettingsUploads.vue`: forced chunking and the auto fallback exclude each other, and the chunk
/// size stays within the server's ceiling (`MAX_CHUNK_SIZE_MIB`, read from `/api/features`).
@Reducer
public struct UploadSettingsFeature {
    @ObservableState
    public struct State: Equatable {
        let serverURL: URL
        public var form = SettingsForm(draft: UploadSettings())
        var maxChunkSizeMiB = UploadSettings.fallbackMaxChunkSizeMiB

        init(serverURL: URL) {
            self.serverURL = serverURL
        }

        var chunkSizeMiB: Int {
            form.draft.chunkSizeMiB(maxMiB: maxChunkSizeMiB)
        }

        var chunkSizeOptions: [Int] {
            let doublings = sequence(first: UploadSettings.minChunkSizeMiB) { $0 * 2 }
                .prefix { $0 <= maxChunkSizeMiB }
            return Set(doublings + [chunkSizeMiB]).sorted()
        }

        public var isDirty: Bool {
            guard let loaded = form.loaded else { return false }
            return form.draft.isChunkedEnabled != loaded.isChunkedEnabled
                || form.draft.isChunkedAutoFallback != loaded.isChunkedAutoFallback
                || chunkSizeMiB != loaded.chunkSizeMiB(maxMiB: maxChunkSizeMiB)
        }

        public var isSaveEnabled: Bool {
            isDirty && !form.isSaving
        }
    }

    public enum Action: Equatable, Sendable {
        case onAppear
        case loadResponse(Result<ServerSettingsSnapshot, FilesClientError>)
        case chunkedChanged(Bool)
        case autoFallbackChanged(Bool)
        case chunkSizeChanged(Int)
        case saveButtonTapped
        case discardButtonTapped
        case saveResponse(Result<UploadSettings, FilesClientError>)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case saved
        }
    }

    @Dependency(\.filesClient) var filesClient

    private enum CancelID { case load, save }

    init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                guard !state.form.isSaving else { return .none }
                state.form.begin()
                return .loadSnapshot(
                    filesClient,
                    serverURL: state.serverURL,
                    cancelID: CancelID.load,
                    response: { .loadResponse($0) }
                )

            case .loadResponse(.success) where state.form.isSaving:
                return .none

            case let .loadResponse(.success(snapshot)):
                if let bytes = snapshot.features?.maxUploadChunkSizeBytes, bytes > 0 {
                    let mib = bytes / UploadSettings.bytesPerMiB
                    state.maxChunkSizeMiB = max(UploadSettings.minChunkSizeMiB, mib)
                }
                state.form.received(snapshot.settings.uploads, isDirty: state.isDirty)
                return .none

            case let .loadResponse(.failure(error)):
                state.form.loadFailed(error.userMessage)
                return .none

            case let .chunkedChanged(isOn):
                state.form.edit { $0.isChunkedEnabled = isOn }
                return .none

            case let .autoFallbackChanged(isOn):
                state.form.edit { $0.isChunkedAutoFallback = isOn }
                return .none

            case let .chunkSizeChanged(mib):
                let clamped = min(max(mib, UploadSettings.minChunkSizeMiB), state.maxChunkSizeMiB)
                state.form.edit { $0.chunkSizeBytes = clamped * UploadSettings.bytesPerMiB }
                return .none

            case .discardButtonTapped:
                state.form.discard()
                return .none

            case .saveButtonTapped:
                guard state.isSaveEnabled else { return .none }
                state.form.saving()
                var toSave = state.form.draft
                if let loaded = state.form.loaded,
                   state.chunkSizeMiB == loaded.chunkSizeMiB(maxMiB: state.maxChunkSizeMiB)
                {
                    toSave.chunkSizeBytes = loaded.chunkSizeBytes
                } else {
                    toSave.chunkSizeBytes = state.chunkSizeMiB * UploadSettings.bytesPerMiB
                }
                return .saveSettings(
                    filesClient,
                    serverURL: state.serverURL,
                    save: .init(
                        patch: SystemSettingsPatch(uploads: toSave),
                        section: \.uploads,
                        missingMessage: "Settings response carried no uploads.",
                        cancelLoad: CancelID.load,
                        cancelSave: CancelID.save
                    ),
                    response: { .saveResponse($0) }
                )

            case let .saveResponse(.success(uploads)):
                state.form.saved(uploads)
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
