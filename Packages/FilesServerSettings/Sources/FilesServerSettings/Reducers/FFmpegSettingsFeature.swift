import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation

/// An admin pointing the server at its `ffmpeg` and `ffprobe` binaries via `PATCH /api/settings`.
/// Mirrors the web client's `SettingsFfmpeg.vue`: a path must be absolute, and an empty field
/// clears the override so the server uses its default.
@Reducer
public struct FFmpegSettingsFeature {
    @ObservableState
    public struct State: Equatable {
        let serverURL: URL
        public var form = SettingsForm(draft: FFmpegSettings())
        var tools: [ServerCapability] = []

        init(serverURL: URL) {
            self.serverURL = serverURL
        }

        /// The draft as it is sent. Spaces are trimmed here and not as the admin types, which
        /// would swallow a space in the middle of a path.
        var trimmedDraft: FFmpegSettings {
            FFmpegSettings(
                ffmpegPath: form.draft.ffmpegPath.trimmingCharacters(in: .whitespaces),
                ffprobePath: form.draft.ffprobePath.trimmingCharacters(in: .whitespaces)
            )
        }

        public var isDirty: Bool {
            form.loaded != nil && trimmedDraft != form.loaded
        }

        /// The paths the admin changed, which is all that is sent.
        var patch: SystemSettingsPatch.FFmpegPatch {
            let trimmed = trimmedDraft
            return SystemSettingsPatch.FFmpegPatch(
                ffmpegPath: trimmed.ffmpegPath == form.loaded?.ffmpegPath ? nil : trimmed.ffmpegPath,
                ffprobePath: trimmed.ffprobePath == form.loaded?.ffprobePath ? nil : trimmed.ffprobePath
            )
        }

        func detectedVersion(of tool: String) -> String? {
            tools.first { $0.name.lowercased() == tool && $0.isAvailable }?.version
        }

        var detectedFFmpegVersion: String? {
            detectedVersion(of: "ffmpeg")
        }

        var detectedFFprobeVersion: String? {
            detectedVersion(of: "ffprobe")
        }

        var isValid: Bool {
            trimmedDraft.isValid
        }

        public var isSaveEnabled: Bool {
            isDirty && isValid && !form.isSaving
        }
    }

    public enum Action: Equatable, Sendable {
        case onAppear
        case loadResponse(Result<SystemSettings, FilesClientError>)
        case capabilitiesResponse(Result<[ServerCapability], FilesClientError>)
        case ffmpegPathChanged(String)
        case ffprobePathChanged(String)
        case saveButtonTapped
        case discardButtonTapped
        case saveResponse(Result<FFmpegSettings, FilesClientError>)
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
                let serverURL = state.serverURL
                let filesClient = filesClient
                return .concatenate(
                    .loadSettings(
                        filesClient,
                        serverURL: serverURL,
                        cancelID: CancelID.load,
                        response: { .loadResponse($0) }
                    ),
                    .run { send in
                        try await send(.capabilitiesResponse(apiResult {
                            try await filesClient.fetchCapabilities(serverURL)
                        }))
                    }
                )

            case .loadResponse(.success) where state.form.isSaving:
                return .none

            case let .loadResponse(.success(settings)):
                state.form.received(settings.ffmpeg, isDirty: state.isDirty)
                return .none

            case let .loadResponse(.failure(error)):
                state.form.loadFailed(error.userMessage)
                return .none

            case let .capabilitiesResponse(.success(tools)):
                state.tools = tools
                return .none

            case .capabilitiesResponse(.failure):
                return .none

            case let .ffmpegPathChanged(path):
                state.form.edit { $0.ffmpegPath = path }
                return .none

            case let .ffprobePathChanged(path):
                state.form.edit { $0.ffprobePath = path }
                return .none

            case .discardButtonTapped:
                state.form.discard()
                return .none

            case .saveButtonTapped:
                guard state.isSaveEnabled else { return .none }
                state.form.saving()
                return .saveSettings(
                    filesClient,
                    serverURL: state.serverURL,
                    save: .init(
                        patch: SystemSettingsPatch(ffmpeg: state.patch),
                        section: \.ffmpeg,
                        missingMessage: "Settings response carried no ffmpeg.",
                        cancelLoad: CancelID.load,
                        cancelSave: CancelID.save
                    ),
                    response: { .saveResponse($0) }
                )

            case let .saveResponse(.success(ffmpeg)):
                state.form.saved(ffmpeg)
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
