import ComposableArchitecture
import CoreModels
import FilesClient
import FolderPickerFeature
import Foundation
import ShareUploads

@Reducer
public struct FilePreferencesFeature {
    public struct State: Equatable {
        var serverURL: URL
        var accountID: String
        var preferencesPhase: DataPhase
        @PresentationState var launchFolderPicker: DestinationPickerFeature.State?
        @Shared(.inMemory(UserPreferences.sharedKey)) var preferences = UserPreferences()
        @Shared(.inMemory(LaunchFolder.sharedKey)) var launchFolder: String?
    }

    public enum Action: Sendable {
        case loadPreferences
        case preferencesResponse(Result<UserPreferences, FilesClientError>)
        case showHiddenFilesToggled(Bool)
        case setShowThumbnails(Bool)
        case launchFolderClearTapped
        case launchFolderChooseTapped
        case launchFolderPicker(PresentationAction<DestinationPickerFeature.Action>)
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.cacheScope) var cacheScope
    @Dependency(\.launchFolders) var launchFolders

    enum CancelID: Hashable { case preferences }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce(reducePreferences)
            .ifLet(\.$launchFolderPicker, action: \.launchFolderPicker) {
                DestinationPickerFeature()
            }
    }

    private func fetchPreferences(serverURL: URL) -> Effect<Action> {
        let filesClient = filesClient
        let cacheScope = cacheScope
        let askingScope = cacheScope.current()
        return .run { send in
            let result = try await apiResult { try await filesClient.fetchPreferences(serverURL) }
            guard cacheScope.current() == askingScope else { return }
            await send(.preferencesResponse(result))
        }
        .cancellable(id: CancelID.preferences, cancelInFlight: true)
    }

    private func saveLaunchFolder(_ state: inout State, _ path: String?) -> Effect<Action> {
        LaunchFolder.save(path, to: state.$launchFolder, accountID: state.accountID, client: launchFolders)
    }

    func reducePreferences(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .loadPreferences:
            return fetchPreferences(serverURL: state.serverURL)

        case let .preferencesResponse(.success(preferences)):
            state.preferencesPhase = .loaded
            state.$preferences.withLock { $0.adopt(preferences) }
            return .none

        case let .preferencesResponse(.failure(error)):
            state.preferencesPhase = .failed(error.userMessage)
            return .none

        case let .showHiddenFilesToggled(value):
            return .syncPreference(.showHiddenFiles, value, in: state.$preferences, serverURL: state.serverURL)

        case let .setShowThumbnails(value):
            return .syncPreference(.showThumbnails, value, in: state.$preferences, serverURL: state.serverURL)

        case .launchFolderClearTapped:
            return saveLaunchFolder(&state, nil)

        case .launchFolderChooseTapped:
            state.launchFolderPicker = DestinationPickerFeature.State(
                serverURL: state.serverURL,
                launchFolderStartingAt: state.launchFolder.map { ($0 as NSString).deletingLastPathComponent } ?? ""
            )
            return .none

        case let .launchFolderPicker(.presented(.delegate(.confirmed(path)))):
            state.launchFolderPicker = nil
            return saveLaunchFolder(&state, path)

        case .launchFolderPicker(.presented(.delegate(.cancelled))):
            state.launchFolderPicker = nil
            return .none

        case .launchFolderPicker:
            return .none
        }
    }
}

extension SettingsFeature.State {
    var preferencesContext: FilePreferencesFeature.State {
        get {
            FilePreferencesFeature.State(
                serverURL: serverURL,
                accountID: uploadDefaults.accountID,
                preferencesPhase: preferencesPhase,
                launchFolderPicker: launchFolderPicker
            )
        }
        set {
            preferencesPhase = newValue.preferencesPhase
            launchFolderPicker = newValue.launchFolderPicker
        }
    }
}
