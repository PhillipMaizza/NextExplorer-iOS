import ComposableArchitecture
import CoreModels
import FilesClient
import FolderPickerFeature
import Foundation

public protocol ExcludedPathsSection: SendableMetatype {
    associatedtype Settings: Equatable, Sendable
    associatedtype Choice: Equatable, Sendable

    static var defaultChoice: Choice { get }
    static var missingMessage: String { get }
    static func section(of settings: SystemSettings) -> Settings?
    static func choice(of settings: Settings) -> Choice
    static func excluded(of settings: Settings) -> ExcludedPaths
    static func lockedBy(_ features: ServerFeatures) -> String?
    static func effectiveChoice(_ features: ServerFeatures) -> Choice
    static func patch(choice: Choice) -> SystemSettingsPatch
    static func patch(excludedPaths: [String]) -> SystemSettingsPatch
}

@Reducer
public struct ExcludedPathsSettingsFeature<Section: ExcludedPathsSection> {
    @ObservableState
    public struct State: Equatable, ExcludedPathsForm {
        let serverURL: URL
        var loaded: Section.Settings?
        public var draftPaths: [String] = []
        public var newPath = ""
        var lockedBy: String?
        public var phase: SettingsFormPhase = .idle
        public var errorMessage: String?
        var effectiveChoice: Section.Choice?
        @Presents var folderPicker: DestinationPickerFeature.State?

        init(serverURL: URL) {
            self.serverURL = serverURL
        }

        public var loadedExcluded: ExcludedPaths? {
            loaded.map(Section.excluded(of:))
        }

        var choice: Section.Choice {
            effectiveChoice ?? loaded.map(Section.choice(of:)) ?? Section.defaultChoice
        }

        var isChoiceLocked: Bool {
            lockedBy != nil || isSaving
        }
    }

    public enum Action: Equatable, Sendable {
        case onAppear
        case loadResponse(Result<ServerSettingsSnapshot, FilesClientError>)
        case choiceChanged(Section.Choice)
        case newPathChanged(String)
        case addPathButtonTapped
        case chooseFolderButtonTapped
        case folderPicker(PresentationAction<DestinationPickerFeature.Action>)
        case pathToggled(String)
        case discardButtonTapped
        case saveButtonTapped
        case saveResponse(Result<Section.Settings, FilesClientError>, replacesPaths: Bool)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case saved
        }
    }

    @Dependency(\.filesClient) var filesClient

    private enum CancelID { case load, save }

    init() {}

    private func save(_ state: inout State, patch: SystemSettingsPatch, replacesPaths: Bool) -> Effect<Action> {
        state.phase = .saving
        state.errorMessage = nil
        let known = state.loadedExcluded?.paths ?? []
        let drafts = state.draftPaths
        let mergedPatch: @Sendable (SystemSettings) -> SystemSettingsPatch = { settings in
            let current = Section.section(of: settings).map { Section.excluded(of: $0).paths } ?? known
            return Section.patch(excludedPaths: drafts.keepingOthersChanges(in: current, since: known))
        }
        return .saveSettings(
            filesClient,
            serverURL: state.serverURL,
            save: .init(
                patch: patch,
                patchOverCurrent: replacesPaths ? mergedPatch : nil,
                section: { Section.section(of: $0) },
                missingMessage: Section.missingMessage,
                cancelLoad: CancelID.load,
                cancelSave: CancelID.save
            ),
            response: { .saveResponse($0, replacesPaths: replacesPaths) }
        )
    }

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                guard !state.isSaving else { return .none }
                state.phase.beginReload()
                state.errorMessage = nil
                return .loadSnapshot(
                    filesClient,
                    serverURL: state.serverURL,
                    cancelID: CancelID.load,
                    response: { .loadResponse($0) }
                )

            case .loadResponse(.success) where state.isSaving:
                return .none

            case let .loadResponse(.success(snapshot)):
                state.phase = .loaded
                if let features = snapshot.features {
                    state.lockedBy = Section.lockedBy(features)
                    state.effectiveChoice = Section.effectiveChoice(features)
                }
                guard let settings = Section.section(of: snapshot.settings) else {
                    state.phase = .unavailable
                    return .none
                }
                let keepsEdits = state.isDirty
                let known = state.loadedExcluded?.paths ?? []
                state.loaded = settings
                state.adopt(
                    serverPaths: Section.excluded(of: settings).paths,
                    since: known,
                    keepingUnsavedEdits: keepsEdits
                )
                return .none

            case let .loadResponse(.failure(error)):
                if state.loaded == nil {
                    state.phase.loadFailed(error.userMessage)
                } else {
                    state.errorMessage = error.userMessage
                }
                return .none

            case let .choiceChanged(choice):
                guard state.lockedBy == nil, !state.isSaving, choice != state.choice else { return .none }
                return save(&state, patch: Section.patch(choice: choice), replacesPaths: false)

            case let .newPathChanged(path):
                state.newPath = path
                return .none

            case .addPathButtonTapped:
                state.addNewPath()
                return .none

            case .chooseFolderButtonTapped:
                guard !state.isSaving else { return .none }
                state.folderPicker = DestinationPickerFeature.State(
                    serverURL: state.serverURL,
                    accessRuleStartingAt: ""
                )
                return .none

            case let .folderPicker(.presented(.delegate(.confirmed(path)))):
                state.exclude(path)
                state.folderPicker = nil
                return .none

            case .folderPicker(.presented(.delegate(.cancelled))):
                state.folderPicker = nil
                return .none

            case .folderPicker:
                return .none

            case let .pathToggled(path):
                state.togglePath(path)
                return .none

            case .discardButtonTapped:
                state.discardPaths()
                return .none

            case .saveButtonTapped:
                guard state.isSaveEnabled else { return .none }
                return save(&state, patch: Section.patch(excludedPaths: state.draftPaths), replacesPaths: true)

            case let .saveResponse(.success(settings), replacesPaths):
                state.phase = .loaded
                let keepsEdits = state.keepsUnsavedEdits(whenReplacing: replacesPaths)
                let known = state.loadedExcluded?.paths ?? []
                state.loaded = settings
                if !replacesPaths {
                    state.effectiveChoice = Section.choice(of: settings)
                }
                state.adopt(
                    serverPaths: Section.excluded(of: settings).paths,
                    since: known,
                    keepingUnsavedEdits: keepsEdits
                )
                return .send(.delegate(.saved))

            case let .saveResponse(.failure(error), _):
                state.phase = .loaded
                state.errorMessage = error.userMessage
                return .none

            case .delegate:
                return .none
            }
        }
        .ifLet(\.$folderPicker, action: \.folderPicker) {
            DestinationPickerFeature()
        }
    }
}

extension ExcludedPathsSettingsFeature.State: ServerSettingsFormState {
    public var hasLoaded: Bool {
        loaded != nil
    }
}
