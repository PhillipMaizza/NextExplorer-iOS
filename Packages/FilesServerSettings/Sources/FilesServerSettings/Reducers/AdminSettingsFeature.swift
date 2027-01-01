import ComposableArchitecture
import CoreModels
import DesignSystem
import Foundation
import Localization

@Reducer
public struct AdminSettingsFeature {
    @ObservableState
    public struct State: Equatable {
        var serverURL: URL
        var isAdmin: Bool
        var userID: String
        public var savedToast: DSToastNotice?
        var dismissedSaveError: String?
        @Presents public var userManagement: UserManagementFeature.State?
        @Presents public var serverDetails: ServerDetailsFeature.State?
        @Presents public var thumbnailSettings: ThumbnailSettingsFeature.State?
        @Presents public var uploadSettings: UploadSettingsFeature.State?
        @Presents public var ffmpegSettings: FFmpegSettingsFeature.State?
        @Presents public var serverTools: ServerToolsFeature.State?
        @Presents public var searchIndexSettings: SearchIndexSettingsFeature.State?
        @Presents public var folderSizeSettings: FolderSizeSettingsFeature.State?
        @Presents public var activityLog: ActivityLogFeature.State?
        @Presents public var trashSettings: TrashSettingsFeature.State?
        @Presents public var versionedFiles: VersionedFilesFeature.State?
        @Presents public var accessRules: AccessRulesFeature.State?
        @Shared(.inMemory(Branding.sharedKey)) var branding = Branding()

        public init(serverURL: URL, isAdmin: Bool, userID: String) {
            self.serverURL = serverURL
            self.isAdmin = isAdmin
            self.userID = userID
        }
    }

    public enum Action: Equatable, Sendable {
        case paneOpened(AdminSettingsFeature.AdminPane)
        case paneLeft(AdminSettingsFeature.AdminPane)
        case savedToastDismissed
        case saveFailureDismissed
        case userChanged(User)
        case userManagement(PresentationAction<UserManagementFeature.Action>)
        case serverDetails(PresentationAction<ServerDetailsFeature.Action>)
        case thumbnailSettings(PresentationAction<ThumbnailSettingsFeature.Action>)
        case uploadSettings(PresentationAction<UploadSettingsFeature.Action>)
        case ffmpegSettings(PresentationAction<FFmpegSettingsFeature.Action>)
        case serverTools(PresentationAction<ServerToolsFeature.Action>)
        case searchIndexSettings(PresentationAction<SearchIndexSettingsFeature.Action>)
        case folderSizeSettings(PresentationAction<FolderSizeSettingsFeature.Action>)
        case activityLog(PresentationAction<ActivityLogFeature.Action>)
        case trashSettings(PresentationAction<TrashSettingsFeature.Action>)
        case versionedFiles(PresentationAction<VersionedFilesFeature.Action>)
        case accessRules(PresentationAction<AccessRulesFeature.Action>)
    }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce(reduceAdmin)
        accountPanes
        contentPanes
        serverPanes
        Reduce { state, _ in
            if state.failedSave == nil {
                state.dismissedSaveError = nil
            }
            return .none
        }
    }

    private var accountPanes: some ReducerOf<Self> {
        EmptyReducer()
            .ifLet(\.$userManagement, action: \.userManagement) { UserManagementFeature() }
            .ifLet(\.$serverDetails, action: \.serverDetails) { ServerDetailsFeature() }
            .ifLet(\.$accessRules, action: \.accessRules) { AccessRulesFeature() }
            .ifLet(\.$activityLog, action: \.activityLog) { ActivityLogFeature() }
    }

    private var contentPanes: some ReducerOf<Self> {
        EmptyReducer()
            .ifLet(\.$thumbnailSettings, action: \.thumbnailSettings) { ThumbnailSettingsFeature() }
            .ifLet(\.$uploadSettings, action: \.uploadSettings) { UploadSettingsFeature() }
            .ifLet(\.$ffmpegSettings, action: \.ffmpegSettings) { FFmpegSettingsFeature() }
            .ifLet(\.$trashSettings, action: \.trashSettings) { TrashSettingsFeature() }
    }

    private var serverPanes: some ReducerOf<Self> {
        EmptyReducer()
            .ifLet(\.$serverTools, action: \.serverTools) { ServerToolsFeature() }
            .ifLet(\.$searchIndexSettings, action: \.searchIndexSettings) { SearchIndexSettingsFeature() }
            .ifLet(\.$folderSizeSettings, action: \.folderSizeSettings) { FolderSizeSettingsFeature() }
            .ifLet(\.$versionedFiles, action: \.versionedFiles) { VersionedFilesFeature() }
    }

    func reduceAdmin(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .paneOpened(pane):
            guard state.isAdmin || pane == .users else { return .none }
            state.open(pane)
            return .none

        case let .paneLeft(pane):
            state.close(pane)
            return .none

        case .thumbnailSettings(.presented(.delegate(.saved))),
             .accessRules(.presented(.delegate(.saved))),
             .uploadSettings(.presented(.delegate(.saved))),
             .ffmpegSettings(.presented(.delegate(.saved))),
             .searchIndexSettings(.presented(.delegate(.saved))),
             .folderSizeSettings(.presented(.delegate(.saved))),
             .activityLog(.presented(.saveSettingsResponse(.success))),
             .trashSettings(.presented(.saveResponse(.success))):
            state.savedToast = DSToastNotice(L10n.Settings.changesSaved, after: state.savedToast)
            return .none

        case .savedToastDismissed:
            state.savedToast = nil
            return .none

        case .saveFailureDismissed:
            state.dismissedSaveError = state.failedSave?.message
            return .none

        case let .userChanged(user):
            state.isAdmin = user.isAdmin
            state.userID = user.id
            return .none

        case .userManagement, .serverDetails, .thumbnailSettings, .uploadSettings, .ffmpegSettings, .serverTools,
             .searchIndexSettings, .folderSizeSettings, .activityLog, .trashSettings, .versionedFiles, .accessRules:
            return .none
        }
    }
}

extension AdminSettingsFeature.State {
    mutating func open(_ pane: AdminSettingsFeature.AdminPane) {
        switch pane {
        case .branding: serverDetails = ServerDetailsFeature.State(serverURL: serverURL, branding: branding)
        case .users: userManagement = UserManagementFeature.State(serverURL: serverURL, currentUserID: userID)
        case .thumbnails: thumbnailSettings = ThumbnailSettingsFeature.State(serverURL: serverURL)
        case .accessRules: accessRules = AccessRulesFeature.State(serverURL: serverURL)
        case .uploads: uploadSettings = UploadSettingsFeature.State(serverURL: serverURL)
        case .searchIndex: searchIndexSettings = SearchIndexSettingsFeature.State(serverURL: serverURL)
        case .folderSize: folderSizeSettings = FolderSizeSettingsFeature.State(serverURL: serverURL)
        case .ffmpeg: ffmpegSettings = FFmpegSettingsFeature.State(serverURL: serverURL)
        case .activity: activityLog = ActivityLogFeature.State(serverURL: serverURL)
        case .trash: trashSettings = TrashSettingsFeature.State(serverURL: serverURL)
        case .versions: versionedFiles = VersionedFilesFeature.State(serverURL: serverURL)
        case .serverTools: serverTools = ServerToolsFeature.State(serverURL: serverURL)
        }
    }

    public func isOpen(_ pane: AdminSettingsFeature.AdminPane) -> Bool {
        switch pane {
        case .branding: serverDetails != nil
        case .users: userManagement != nil
        case .thumbnails: thumbnailSettings != nil
        case .accessRules: accessRules != nil
        case .uploads: uploadSettings != nil
        case .searchIndex: searchIndexSettings != nil
        case .folderSize: folderSizeSettings != nil
        case .ffmpeg: ffmpegSettings != nil
        case .activity: activityLog != nil
        case .trash: trashSettings != nil
        case .versions: versionedFiles != nil
        case .serverTools: serverTools != nil
        }
    }

    mutating func close(_ pane: AdminSettingsFeature.AdminPane) {
        switch pane {
        case .branding: serverDetails = nil
        case .users: userManagement = nil
        case .thumbnails: thumbnailSettings = nil
        case .accessRules: accessRules = nil
        case .uploads: uploadSettings = nil
        case .searchIndex: searchIndexSettings = nil
        case .folderSize: folderSizeSettings = nil
        case .ffmpeg: ffmpegSettings = nil
        case .activity: activityLog = nil
        case .trash: trashSettings = nil
        case .versions: versionedFiles = nil
        case .serverTools: serverTools = nil
        }
    }
}
