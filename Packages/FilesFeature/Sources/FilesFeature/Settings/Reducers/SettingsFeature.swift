import AppStorageKeys
import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Foundation
import Localization
import NetworkClient
import ShareUploads

/// Account info, the two `user_settings` preferences that affect anything this app has
/// built (`showHiddenFiles`, `showThumbnails`, see `UserPreferences`), and sign out.
/// The sign out network call itself is owned by the parent (`AuthenticatedFeature`,
/// which already holds `authClient`); this only surfaces the confirmed tap and
/// displays whatever `accountChange` the parent drives back down.
@Reducer
public struct SettingsFeature {
    @ObservableState
    public struct State: Equatable {
        public var serverURL: URL
        public var user: User
        public var accountChange = AccountChange.idle
        public var accountPanel = AccountPanel.closed

        public enum AccountPanel: Equatable, Sendable {
            case closed
            case accounts
            case addAccount

            var isOpen: Bool {
                self != .closed
            }
        }

        public enum AccountChange: Equatable, Sendable {
            case idle
            case confirmingSignOut
            case signingOut
            case leaving
            /// Set by the parent when a sign out, removal or switch could not read the stored
            /// accounts, so the screen says why nothing happened; cleared when the next one starts.
            case failed
            case signOutFailed
        }

        /// Whether the account has a password, from `GET /api/auth/methods`.
        public var passwordStatus: PasswordStatus = .unknown
        /// Whether the server allows password sign in, from `GET /api/auth/status`.
        public var localSignInStatus: LocalSignInStatus = .unknown
        public var pendingSelection: SettingsCategory?
        public var prompt: Prompt?

        public enum Prompt: Equatable, Sendable {
            case discardChanges
            case licenses
        }

        @Shared(.appStorage(AppStorageKeys.macSettingsPane)) public var macCategory = SettingsCategory.appearance
        var windowOwnerAccountID: String?

        /// Held by the feature, not created inline in the view: a `Store` built in a
        /// `NavigationLink`'s destination builder is torn down and rebuilt empty on any
        /// parent re render, such as returning from the background, which is what left the
        /// user list blank.
        @Presents public var userManagement: UserManagementFeature.State?
        @Presents public var changePassword: ChangePasswordFeature.State?
        @Presents public var twoFactor: TwoFactorFeature.State?
        @Presents public var apiTokens: APITokensFeature.State?
        @Presents public var serverDetails: ServerDetailsFeature.State?
        @Presents public var thumbnailSettings: ThumbnailSettingsFeature.State?
        @Presents public var uploadSettings: UploadSettingsFeature.State?
        @Presents public var ffmpegSettings: FFmpegSettingsFeature.State?
        @Presents public var launchFolderPicker: DestinationPickerFeature.State?
        @Presents public var serverTools: ServerToolsFeature.State?
        @Presents public var searchIndexSettings: SearchIndexSettingsFeature.State?
        @Presents public var folderSizeSettings: FolderSizeSettingsFeature.State?
        @Presents public var activityLog: ActivityLogFeature.State?
        @Presents public var trashSettings: TrashSettingsFeature.State?
        @Presents public var versionedFiles: VersionedFilesFeature.State?
        @Presents public var accessRules: AccessRulesFeature.State?
        @Presents public var offlineSelection: OfflineSelectionFeature.State?
        @Presents public var offlineManage: OfflineManageFeature.State?
        @Presents public var tipJar: TipJarFeature.State?
        @Presents public var clientCertificate: ClientCertificateFeature.State?
        public var clientCertificateStatus: ClientCertificateFeature.Status = .loading
        public var uploadDefaults: UploadDefaultsFeature.State
        /// One shot signal: set when a tip completes so the view can raise the thank you toast,
        /// cleared by `tipToastShown`.
        public var tipToast: String?
        public var savedToast: String?
        /// Server branding, fetched on appear and shared with `ServerDetailsFeature` so an
        /// admin's edit there is reflected in the server row the moment it saves.
        @Shared(.inMemory(Branding.sharedKey)) public var branding = Branding()
        @Shared(.inMemory(LaunchFolder.sharedKey)) public var launchFolder: String?
        /// Shared with `BrowseFeature` under the same in memory key, so toggling
        /// SampleName.showHiddenFiles here is reflected immediately in an already open folder.
        @Shared(.inMemory(UserPreferences.sharedKey)) public var preferences = UserPreferences()
        /// Current account's downloads scope, so the size/existence checks count only this
        /// account's files. Shared with `BrowseFeature`/`OfflineTabFeature` under one key.
        @Shared(.inMemory(DownloadAccountScope.sharedKey)) public var downloadScope = ""
        /// Every signed in account for the multiserver switcher, published by `AppFeature`. The
        /// actual switch / remove / add work is owned upstream (it needs `authClient`); this only
        /// renders the list and emits intent.
        @Shared(.inMemory(AccountSummary.sharedKey)) public var accounts: [AccountSummary] = []
        /// Set when the user taps to sign an account out of the switcher, driving the confirm
        /// dialog; cleared on cancel or confirm.
        public var accountPendingRemoval: AccountSummary?
        public var accountPendingSwitch: String?
        public var preferencesPhase: DataPhase = .idle
        public var removeAllDownloadsPhase: ConfirmPhase = .idle
        /// Checked independently of the Downloads tab's own state (which may never have
        /// loaded, if the user hasn't visited that tab this session): this is what actually
        /// disables "Remove All Downloads" until there's proof there's nothing to remove.
        public var hasDownloads = true
        public var downloadsSize: Int64 = 0
        public var cacheSize: Int64 = 0
        /// The section pages open over the root (General, Display, ...). Held here rather than in
        /// the view so the open page survives the tab bar rebuilding its views.
        public var pages: [SettingsPage] = []
        var categoryPath: [SettingsCategory] = []

        /// Offline is one row (Download Files for Offline Use) until something is downloaded or a
        /// run is showing its progress; only then does it earn a page of its own. Until then its
        /// menu row opens the picker straight away.
        public var isOfflineOnItsOwnPage: Bool {
            offlineSize > 0 || offlineProgress.phase != .idle
        }

        public var clearCachePhase: ConfirmPhase = .idle
        /// Durable offline store size for this account, read from `OfflineFileStore` on appear and
        /// refreshed when a download run completes.
        public var offlineSize: Int64 = 0
        public var removeOfflinePhase: ConfirmPhase = .idle
        /// Live offline download progress, published by the session lifetime engine so this screen
        /// reflects a run started here even after the user navigated away and back.
        @Shared(.inMemory(OfflineDownloadProgress.sharedKey)) public var offlineProgress = OfflineDownloadProgress()

        /// `GET /api/features`, once it answers. Server disk usage (one row per volume) shows only
        /// when it reports `volumeUsage.enabled`, the ONLYOFFICE switch only when it offers office types.
        public var features: ServerFeatures?
        public var isVolumeUsageEnabled: Bool {
            features?.isVolumeUsageEnabled ?? false
        }

        public var isOfficeEditorAvailable: Bool {
            !(features?.officeExtensions.isEmpty ?? true)
        }

        public var serverUsage: IdentifiedArrayOf<VolumeUsage> = []

        public init(serverURL: URL, user: User) {
            self.serverURL = serverURL
            self.user = user
            uploadDefaults = UploadDefaultsFeature.State(
                serverURL: serverURL,
                accountID: Self.accountID(serverURL: serverURL, username: user.username)
            )
        }
    }

    public enum Action: Sendable {
        case onAppear
        /// Asks the server which sign in rows the account gets, for a menu shown before Settings.
        case signInStatusRequested
        case pagesChanged([SettingsPage])
        case userManagementButtonTapped
        case userManagement(PresentationAction<UserManagementFeature.Action>)
        case changePasswordButtonTapped
        case twoFactorButtonTapped
        case accountSettingsTapped
        case categoryPathChanged([SettingsCategory])
        case accountPanelChanged(State.AccountPanel)
        case requireSignInChanged(RequireSignIn?)
        case apiTokensButtonTapped
        case authMethodsResponse(Result<[SignInMethod], FilesClientError>)
        case authStatusResponse(Result<AuthStatus, FilesClientError>)
        case changePassword(PresentationAction<ChangePasswordFeature.Action>)
        case twoFactor(PresentationAction<TwoFactorFeature.Action>)
        case apiTokens(PresentationAction<APITokensFeature.Action>)
        case serverDetailsButtonTapped
        case serverDetails(PresentationAction<ServerDetailsFeature.Action>)
        case thumbnailSettingsButtonTapped
        case thumbnailSettings(PresentationAction<ThumbnailSettingsFeature.Action>)
        case uploadSettingsButtonTapped
        case uploadSettings(PresentationAction<UploadSettingsFeature.Action>)
        case serverToolsButtonTapped
        case serverTools(PresentationAction<ServerToolsFeature.Action>)
        case ffmpegSettingsButtonTapped
        case ffmpegSettings(PresentationAction<FFmpegSettingsFeature.Action>)
        case launchFolderPicker(PresentationAction<DestinationPickerFeature.Action>)
        case searchIndexSettingsButtonTapped
        case searchIndexSettings(PresentationAction<SearchIndexSettingsFeature.Action>)
        case folderSizeSettingsButtonTapped
        case folderSizeSettings(PresentationAction<FolderSizeSettingsFeature.Action>)
        case activityLogButtonTapped
        case activityLog(PresentationAction<ActivityLogFeature.Action>)
        case trashSettingsButtonTapped
        case trashSettings(PresentationAction<TrashSettingsFeature.Action>)
        case versionedFilesButtonTapped
        case versionedFiles(PresentationAction<VersionedFilesFeature.Action>)
        case accessRulesButtonTapped
        case accessRules(PresentationAction<AccessRulesFeature.Action>)
        /// The Mac Settings window left an admin pane (another category, or the window closed):
        /// it is released so coming back loads it fresh.
        case adminPaneLeft(AdminPane)
        case macCategorySelected(SettingsCategory)
        case categoryLeft(SettingsCategory)
        case selectionDiscardConfirmed
        case selectionDiscardCancelled
        case discardPromptRequested
        case licensesTapped
        case promptDismissed(State.Prompt)
        case macWindowAppeared
        case macWindowDisappeared
        case offlineDownloadButtonTapped
        case offlineSelection(PresentationAction<OfflineSelectionFeature.Action>)
        case offlineManageButtonTapped
        case offlineManage(PresentationAction<OfflineManageFeature.Action>)
        case cancelOfflineDownloadTapped
        case openDownloadQueueTapped
        case resyncOfflineTapped
        case removeOfflineTapped
        case removeOfflineCancelled
        case removeOfflineConfirmed
        case refreshOfflineSize
        case offlineSizeResponse(Int64)
        case tipJarButtonTapped
        case tipThanked
        case tipJar(PresentationAction<TipJarFeature.Action>)
        case clientCertificateButtonTapped
        case clientCertificateStatusLoaded(ClientCertificateSummary?)
        case clientCertificate(PresentationAction<ClientCertificateFeature.Action>)
        case uploadDefaults(UploadDefaultsFeature.Action)
        case tipToastShown
        case savedToastShown
        case brandingResponse(Result<Branding, FilesClientError>)
        case serverFeaturesResponse(ServerFeatures)
        case volumesResponse([Volume])
        case serverUsageResponse(path: String, Result<StorageUsage, FilesClientError>)
        case loadPreferences
        case launchFolderClearTapped
        case launchFolderChooseTapped
        case preferencesResponse(Result<UserPreferences, FilesClientError>)
        case showHiddenFilesToggled(Bool)
        case setShowThumbnails(Bool)
        case signOutButtonTapped
        case cancelSignOutTapped
        case confirmSignOutTapped
        case switchAccountTapped(String)
        case addAccountTapped(on: URL?)
        case removeAccountTapped(AccountSummary)
        case removeAccountCancelled
        case switchDiscardingChangesConfirmed
        case switchDiscardingChangesCancelled
        case removeAccountConfirmed
        case removeAllDownloadsTapped
        case removeAllDownloadsCancelled
        case removeAllDownloadsConfirmed
        case removeAllDownloadsResponse
        case hasDownloadsResponse(Bool)
        case downloadsSizeResponse(Int64)
        case cacheSizeResponse(Int64)
        case clearCacheTapped
        case clearCacheCancelled
        case clearCacheConfirmed
        case clearCacheResponse
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case signOutButtonTapped
            /// Pinned roots were removed from the manage list: the engine drops a run that still holds them.
            case offlineRootsRemoved
            /// Every local download was just deleted: `MainTabFeature` clears the
            /// Downloads tab's list without waiting for it to rescan the (now empty) disk.
            case allDownloadsRemoved
            /// Multiserver switcher intent, handled upstream where `authClient` lives.
            case switchAccount(String)
            case removeAccount(String)
            case addAccountRequested(on: URL?)
            case requireSignInChanged(accountID: String, RequireSignIn?)
            /// Offline download intent, handled by the session lifetime `OfflineDownloadsFeature`
            /// engine that `MainTabFeature` owns (Settings is torn down on a tab switch; the engine
            /// is not).
            case startOfflineDownload([FileItem])
            case cancelOfflineDownload
            case openDownloadQueue
            case resyncOffline
            case removeOfflineFiles
        }
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.localDownloadStore) var localDownloadStore
    @Dependency(\.previewCacheStore) var previewCacheStore
    @Dependency(\.directoryCacheStore) var directoryCacheStore
    @Dependency(\.jsonCacheStore) var jsonCacheStore
    @Dependency(\.localThumbnailStore) var localThumbnailStore

    @Dependency(\.offlineFileStore) var offlineFileStore
    @Dependency(\.clientCertificateClient) var clientCertificateClient
    @Dependency(\.cacheScope) var cacheScope
    @Dependency(\.launchFolders) var launchFolders

    enum CancelID: Hashable { case serverUsage, volumeUsage, offlineSize,
                                   authMethods, authStatus, preferences
    }

    public init() {}

    public var body: some ReducerOf<Self> {
        Scope(state: \.uploadDefaults, action: \.uploadDefaults) {
            UploadDefaultsFeature()
        }
        Reduce(reduceSettings)
            .ifLet(\.$launchFolderPicker, action: \.launchFolderPicker) {
                DestinationPickerFeature()
            }
            .ifLet(\.$userManagement, action: \.userManagement) {
                UserManagementFeature()
            }
            .ifLet(\.$changePassword, action: \.changePassword) {
                ChangePasswordFeature()
            }
            .ifLet(\.$twoFactor, action: \.twoFactor) {
                TwoFactorFeature()
            }
            .ifLet(\.$apiTokens, action: \.apiTokens) {
                APITokensFeature()
            }
            .ifLet(\.$serverDetails, action: \.serverDetails) {
                ServerDetailsFeature()
            }
            .ifLet(\.$thumbnailSettings, action: \.thumbnailSettings) {
                ThumbnailSettingsFeature()
            }
            .ifLet(\.$accessRules, action: \.accessRules) {
                AccessRulesFeature()
            }
            .ifLet(\.$offlineSelection, action: \.offlineSelection) {
                OfflineSelectionFeature()
            }
            .ifLet(\.$offlineManage, action: \.offlineManage) {
                OfflineManageFeature()
            }
            .ifLet(\.$clientCertificate, action: \.clientCertificate) {
                ClientCertificateFeature()
            }
            .ifLet(\.$tipJar, action: \.tipJar) {
                TipJarFeature()
            }
        EmptyReducer()
            .ifLet(\.$uploadSettings, action: \.uploadSettings) {
                UploadSettingsFeature()
            }
            .ifLet(\.$ffmpegSettings, action: \.ffmpegSettings) {
                FFmpegSettingsFeature()
            }
            .ifLet(\.$serverTools, action: \.serverTools) {
                ServerToolsFeature()
            }
            .ifLet(\.$searchIndexSettings, action: \.searchIndexSettings) {
                SearchIndexSettingsFeature()
            }
            .ifLet(\.$folderSizeSettings, action: \.folderSizeSettings) {
                FolderSizeSettingsFeature()
            }
        EmptyReducer()
            .ifLet(\.$activityLog, action: \.activityLog) {
                ActivityLogFeature()
            }
            .ifLet(\.$trashSettings, action: \.trashSettings) {
                TrashSettingsFeature()
            }
            .ifLet(\.$versionedFiles, action: \.versionedFiles) {
                VersionedFilesFeature()
            }
    }
}

extension SettingsFeature {
    func saveLaunchFolder(_ state: inout State, _ path: String?) -> Effect<Action> {
        LaunchFolder.save(
            path,
            to: state.$launchFolder,
            accountID: state.uploadDefaults.accountID,
            client: launchFolders
        )
    }
}
