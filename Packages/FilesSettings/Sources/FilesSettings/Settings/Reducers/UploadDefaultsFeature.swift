import ComposableArchitecture
import FolderPickerFeature
import Foundation
import Localization
import ShareUploads

/// Settings for files shared to NextExplorer from other apps (the Share Extension and "Open in
/// NextExplorer"), per account: the folder they start in, and whether to upload there without
/// asking. Stored in the App Group, where the extension reads it.
@Reducer
public struct UploadDefaultsFeature {
    @ObservableState
    public struct State: Equatable, Sendable {
        var serverURL: URL
        /// `SessionCredentials.accountID` of the signed in account.
        public var accountID: String
        var defaults = UploadDefaults()

        /// The default folder as a row shows it: its path, or "None" when there is none.
        var folderTitle: String {
            defaults.folderPath.flatMap { $0.isEmpty ? nil : $0 } ?? L10n.Settings.uploadDefaultsFolderNone
        }

        @Presents var folderPicker: DestinationPickerFeature.State?

        init(serverURL: URL, accountID: String) {
            self.serverURL = serverURL
            self.accountID = accountID
        }

        static let maxUploadMegabytesRange = 0 ... 99_999
        static let maxUploadMegabytesStep = 100

        var maxUploadMegabytes: Int {
            defaults.maxUploadMegabytes ?? Self.maxUploadMegabytesRange.lowerBound
        }

        var hasFolder: Bool {
            !(defaults.folderPath ?? "").isEmpty
        }
    }

    public enum Action: Equatable, Sendable {
        case onAppear
        case chooseFolderButtonTapped
        case askEachTimeButtonTapped
        case shouldUploadWithoutAskingChanged(Bool)
        case maxUploadMegabytesChanged(Int)
        case folderPicker(PresentationAction<DestinationPickerFeature.Action>)
    }

    @Dependency(\.uploadDefaults) var uploadDefaults

    init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                state.defaults = uploadDefaults.load(state.accountID)
                return .none

            case .chooseFolderButtonTapped:
                state.folderPicker = DestinationPickerFeature.State(
                    serverURL: state.serverURL,
                    uploadStartingAt: state.defaults.folderPath ?? ""
                )
                return .none

            case let .folderPicker(.presented(.delegate(.confirmed(destination)))):
                state.defaults.folderPath = destination
                return .merge(.send(.folderPicker(.dismiss)), save(state))

            case .folderPicker(.presented(.delegate(.cancelled))):
                return .send(.folderPicker(.dismiss))

            case .folderPicker:
                return .none

            case .askEachTimeButtonTapped:
                state.defaults = UploadDefaults(maxUploadMegabytes: state.defaults.maxUploadMegabytes)
                return save(state)

            case let .shouldUploadWithoutAskingChanged(isOn):
                guard state.hasFolder || !isOn else { return .none }
                state.defaults.shouldUploadWithoutAsking = isOn
                return save(state)

            case let .maxUploadMegabytesChanged(megabytes):
                state.defaults.maxUploadMegabytes = megabytes > 0 ? megabytes : nil
                return save(state)
            }
        }
        .ifLet(\.$folderPicker, action: \.folderPicker) {
            DestinationPickerFeature()
        }
    }

    private func save(_ state: State) -> Effect<Action> {
        let uploadDefaults = uploadDefaults
        let accountID = state.accountID
        let defaults = state.defaults
        return .run { _ in uploadDefaults.save(accountID, defaults) }
    }
}
