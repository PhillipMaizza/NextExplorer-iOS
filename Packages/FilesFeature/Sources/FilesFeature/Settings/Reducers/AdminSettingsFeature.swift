import ComposableArchitecture
import CoreModels
import Foundation
import Localization

@Reducer
public struct AdminSettingsFeature {
    @ObservableState
    public struct State: Equatable {
        var serverURL: URL
        var isAdmin: Bool
        var savedToast: String?
        @Presents var userManagement: UserManagementFeature.State?
        @Presents var serverDetails: ServerDetailsFeature.State?
        @Presents var thumbnailSettings: ThumbnailSettingsFeature.State?
        @Presents var uploadSettings: UploadSettingsFeature.State?
        @Presents var ffmpegSettings: FFmpegSettingsFeature.State?
        @Presents var serverTools: ServerToolsFeature.State?
        @Presents var searchIndexSettings: SearchIndexSettingsFeature.State?
        @Presents var folderSizeSettings: FolderSizeSettingsFeature.State?
        @Presents var activityLog: ActivityLogFeature.State?
        @Presents var trashSettings: TrashSettingsFeature.State?
        @Presents var versionedFiles: VersionedFilesFeature.State?
        @Presents var accessRules: AccessRulesFeature.State?
        @Shared(.inMemory(Branding.sharedKey)) var branding = Branding()
        var userID: String
    }

    public enum Action: Equatable, Sendable {
        case paneOpened(SettingsFeature.AdminPane)
        case paneLeft(SettingsFeature.AdminPane)
        case savedToastShown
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
            .ifLet(\.$userManagement, action: \.userManagement) { UserManagementFeature() }
            .ifLet(\.$serverDetails, action: \.serverDetails) { ServerDetailsFeature() }
            .ifLet(\.$thumbnailSettings, action: \.thumbnailSettings) { ThumbnailSettingsFeature() }
            .ifLet(\.$uploadSettings, action: \.uploadSettings) { UploadSettingsFeature() }
            .ifLet(\.$ffmpegSettings, action: \.ffmpegSettings) { FFmpegSettingsFeature() }
            .ifLet(\.$serverTools, action: \.serverTools) { ServerToolsFeature() }
            .ifLet(\.$searchIndexSettings, action: \.searchIndexSettings) { SearchIndexSettingsFeature() }
            .ifLet(\.$folderSizeSettings, action: \.folderSizeSettings) { FolderSizeSettingsFeature() }
            .ifLet(\.$activityLog, action: \.activityLog) { ActivityLogFeature() }
            .ifLet(\.$trashSettings, action: \.trashSettings) { TrashSettingsFeature() }
            .ifLet(\.$versionedFiles, action: \.versionedFiles) { VersionedFilesFeature() }
            .ifLet(\.$accessRules, action: \.accessRules) { AccessRulesFeature() }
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
            state.savedToast = L10n.Settings.changesSaved
            return .none

        case .savedToastShown:
            state.savedToast = nil
            return .none

        case .userManagement, .serverDetails, .thumbnailSettings, .uploadSettings, .ffmpegSettings, .serverTools,
             .searchIndexSettings, .folderSizeSettings, .activityLog, .trashSettings, .versionedFiles, .accessRules:
            return .none
        }
    }
}

extension AdminSettingsFeature.State {
    mutating func open(_ pane: SettingsFeature.AdminPane) {
        switch pane {
        case .server: serverDetails = ServerDetailsFeature.State(serverURL: serverURL, branding: branding)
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

    mutating func close(_ pane: SettingsFeature.AdminPane) {
        switch pane {
        case .server: serverDetails = nil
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

extension SettingsFeature.State {
    var adminContext: AdminSettingsFeature.State {
        get {
            AdminSettingsFeature.State(
                serverURL: serverURL,
                isAdmin: user.isAdmin,
                savedToast: savedToast,
                userManagement: userManagement,
                serverDetails: serverDetails,
                thumbnailSettings: thumbnailSettings,
                uploadSettings: uploadSettings,
                ffmpegSettings: ffmpegSettings,
                serverTools: serverTools,
                searchIndexSettings: searchIndexSettings,
                folderSizeSettings: folderSizeSettings,
                activityLog: activityLog,
                trashSettings: trashSettings,
                versionedFiles: versionedFiles,
                accessRules: accessRules,
                userID: user.id
            )
        }
        set {
            savedToast = newValue.savedToast
            userManagement = newValue.userManagement
            serverDetails = newValue.serverDetails
            thumbnailSettings = newValue.thumbnailSettings
            uploadSettings = newValue.uploadSettings
            ffmpegSettings = newValue.ffmpegSettings
            serverTools = newValue.serverTools
            searchIndexSettings = newValue.searchIndexSettings
            folderSizeSettings = newValue.folderSizeSettings
            activityLog = newValue.activityLog
            trashSettings = newValue.trashSettings
            versionedFiles = newValue.versionedFiles
            accessRules = newValue.accessRules
        }
    }
}
