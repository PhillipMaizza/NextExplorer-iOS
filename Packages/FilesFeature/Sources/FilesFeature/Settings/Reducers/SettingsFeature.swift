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
    /// Whether the account can use the password rows: a single sign on account has no password
    /// until it adds one.
    public enum PasswordStatus: Equatable, Sendable {
        /// Not answered yet.
        case unknown
        case present
        case absent
        /// Asked, but the server gave no answer: the rows stay, since the account may well have one.
        case unconfirmed
    }

    /// Whether the server lets accounts sign in with a password, from `GET /api/auth/status`.
    public enum LocalSignInStatus: Equatable, Sendable {
        /// Not answered yet.
        case unknown
        case enabled
        case disabled
        /// Asked, but the server gave no answer: the rows stay, since the server may well allow it.
        case unconfirmed
    }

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

        public var isSigningOut: Bool {
            accountChange == .signingOut || accountChange == .leaving
        }

        public var isConfirmingSignOut: Bool {
            [.confirmingSignOut, .signingOut, .signOutFailed].contains(accountChange)
        }

        public var hasAccountChangeFailed: Bool {
            accountChange == .failed || accountChange == .signOutFailed
        }

        public mutating func accountChangeFailed() {
            accountChange = accountChange == .signingOut ? .signOutFailed : .failed
        }

        public mutating func clearAccountChangeFailure() {
            switch accountChange {
            case .failed: accountChange = .idle
            case .signOutFailed: accountChange = .confirmingSignOut
            case .idle, .confirmingSignOut, .signingOut, .leaving: break
            }
        }

        /// Whether the account has a password, from `GET /api/auth/methods`.
        public var passwordStatus: PasswordStatus = .unknown
        /// Whether the server allows password sign in, from `GET /api/auth/status`.
        public var localSignInStatus: LocalSignInStatus = .unknown
        public var pendingSelection: SettingsCategory?

        /// A password does nothing on a server that has password sign in off (`AUTH_MODE=oidc`).
        /// Hidden until the server answers, so a row the account cannot use never shows for a moment.
        public var shouldShowPasswordRow: Bool {
            localSignInStatus == .enabled || localSignInStatus == .unconfirmed
        }

        /// The second factor guards the password sign in, so it needs both the server to allow
        /// that sign in and the account to have a password. The web app hides it the same way.
        public var shouldShowTwoFactorRow: Bool {
            shouldShowPasswordRow && (passwordStatus == .present || passwordStatus == .unconfirmed)
        }

        /// Both answers are in, so asking again would change nothing.
        var isSignInStatusSettled: Bool {
            [.present, .absent].contains(passwordStatus) && [.enabled, .disabled].contains(localSignInStatus)
        }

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
        /// The client certificate presented to this account's server, shown on its Settings row.
        public var clientCertificateStatus: ClientCertificateFeature.Status = .loading
        /// Where files shared from other apps go for this account.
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
        /// "Show Hidden Files" here is reflected immediately in an already open folder.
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

        var hasUnsavedAdminChanges: Bool {
            AdminPane.allCases.contains(where: hasUnsavedChanges(in:))
        }

        func hasUnsavedChanges(in pane: AdminPane) -> Bool {
            switch pane {
            case .server: serverDetails?.isDirty == true
            case .thumbnails: thumbnailSettings?.isDirty == true
            case .accessRules: accessRules?.isDirty == true
            case .uploads: uploadSettings?.isDirty == true
            case .searchIndex: searchIndexSettings?.isDirty == true
            case .folderSize: folderSizeSettings?.isDirty == true
            case .ffmpeg: ffmpegSettings?.isDirty == true
            case .activity: activityLog?.isSettingsDirty == true
            case .trash: trashSettings?.isDirty == true
            case .users: userManagement?.isProfileDirty == true
            case .versions, .serverTools: false
            }
        }

        var accountID: String {
            Self.accountID(serverURL: serverURL, username: user.username)
        }

        private static func accountID(serverURL: URL, username: String) -> String {
            serverURL.absoluteString + "|" + username
        }
    }

    public struct VolumeUsage: Equatable, Identifiable, Sendable {
        public let volume: Volume
        public var usage: StorageUsage?

        public var id: String {
            volume.path
        }
    }

    /// The admin pages the Mac Settings window shows as panes of their own.
    public enum AdminPane: Equatable, Sendable, CaseIterable {
        case server, users, thumbnails, accessRules
        case uploads, searchIndex, folderSize, ffmpeg, activity, trash, versions, serverTools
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
        case pendingSelectionChanged(SettingsCategory?)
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
        case setShowHiddenFiles(Bool)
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

    /// What "Clear Cache" frees: previews and downloads in the preview cache, the saved folder and
    /// list copies, and the thumbnails seeded for files shared into the app.
    static func cacheSizeBytes(
        scope: String,
        preview: PreviewCacheStore,
        directories: DirectoryCacheStore,
        lists: JSONCacheStore,
        uploadThumbnails: LocalThumbnailStore
    ) -> Int64 {
        CacheAccountScope.withPinned(scope) {
            preview.size(scope) + directories.totalSizeBytes() + lists.totalSizeBytes() + uploadThumbnails
                .totalSizeBytes()
        }
    }

    @Dependency(\.offlineFileStore) var offlineFileStore
    @Dependency(\.clientCertificateClient) var clientCertificateClient
    @Dependency(\.cacheScope) var cacheScope
    @Dependency(\.launchFolders) var launchFolders

    private enum CancelID: Hashable { case serverUsage, volumeUsage, offlineSize,
                                           authMethods, authStatus, preferences
    }

    public init() {}

    /// Which sign in rows the account gets. The rows arrive in the list's own motion.
    private func loadSignInStatus(serverURL: URL) -> Effect<Action> {
        let filesClient = filesClient
        return .merge(
            .run { send in
                try await send(
                    .authMethodsResponse(apiResult { try await filesClient.fetchAuthMethods(serverURL) }),
                    animation: DSMotion.listDiff
                )
            }
            .cancellable(id: CancelID.authMethods, cancelInFlight: true),
            .run { send in
                try await send(
                    .authStatusResponse(apiResult { try await filesClient.fetchAuthStatus(serverURL) }),
                    animation: DSMotion.listDiff
                )
            }
            .cancellable(id: CancelID.authStatus, cancelInFlight: true)
        )
    }

    private func core(into state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .userManagementButtonTapped:
            state.userManagement = UserManagementFeature.State(
                serverURL: state.serverURL,
                currentUserID: state.user.id
            )
            return .none

        case .userManagement:
            return .none

        case .changePasswordButtonTapped:
            state.changePassword = ChangePasswordFeature.State(
                serverURL: state.serverURL,
                mode: state.passwordStatus == .absent ? .add : .change
            )
            return .none

        case let .authMethodsResponse(.success(methods)):
            state.passwordStatus = methods.hasPassword ? .present : .absent
            return .none

        case .authMethodsResponse(.failure):
            if state.passwordStatus == .unknown {
                state.passwordStatus = .unconfirmed
            }
            return .none

        case let .authStatusResponse(.success(status)):
            state.localSignInStatus = status.isLocalEnabled ? .enabled : .disabled
            return .none

        case .authStatusResponse(.failure):
            if state.localSignInStatus == .unknown {
                state.localSignInStatus = .unconfirmed
            }
            return .none

        case .signInStatusRequested:
            guard !state.isSignInStatusSettled else { return .none }
            return loadSignInStatus(serverURL: state.serverURL)

        case .changePassword(.presented(.delegate(.passwordAdded))):
            state.passwordStatus = .present
            state.changePassword = nil
            return .none

        case .changePassword:
            return .none

        case let .requireSignInChanged(requireSignIn):
            let accountID = state.activeAccount.id
            state.$accounts.withLock { accounts in
                guard let index = accounts.firstIndex(where: { $0.id == accountID }) else { return }
                accounts[index].requireSignIn = requireSignIn
            }
            return .send(.delegate(.requireSignInChanged(accountID: accountID, requireSignIn)))

        case .twoFactorButtonTapped:
            state.twoFactor = TwoFactorFeature.State(serverURL: state.serverURL)
            return .none

        case .twoFactor:
            return .none

        case .accountSettingsTapped:
            state.categoryPath = [.accounts]
            return .none

        case let .accountPanelChanged(panel):
            state.accountPanel = panel
            return .none

        case let .categoryPathChanged(path):
            state.categoryPath = path
            return .none

        case .apiTokensButtonTapped:
            state.apiTokens = APITokensFeature.State(
                serverURL: state.serverURL,
                isPasswordRequired: state.passwordStatus != .absent
            )
            return .none

        case .apiTokens:
            return .none

        case .serverDetailsButtonTapped:
            guard state.user.isAdmin else { return .none }
            state.serverDetails = ServerDetailsFeature.State(
                serverURL: state.serverURL,
                branding: state.branding
            )
            return .none

        case .serverDetails:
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

        case .thumbnailSettingsButtonTapped:
            guard state.user.isAdmin else { return .none }
            state.thumbnailSettings = ThumbnailSettingsFeature.State(serverURL: state.serverURL)
            return .none

        case .thumbnailSettings:
            return .none

        case .accessRulesButtonTapped:
            guard state.user.isAdmin else { return .none }
            state.accessRules = AccessRulesFeature.State(serverURL: state.serverURL)
            return .none

        case .accessRules:
            return .none

        case .uploadSettingsButtonTapped:
            guard state.user.isAdmin else { return .none }
            state.uploadSettings = UploadSettingsFeature.State(serverURL: state.serverURL)
            return .none

        case .uploadSettings:
            return .none

        case .serverToolsButtonTapped:
            guard state.user.isAdmin else { return .none }
            state.serverTools = ServerToolsFeature.State(serverURL: state.serverURL)
            return .none

        case .serverTools:
            return .none

        case .ffmpegSettingsButtonTapped:
            guard state.user.isAdmin else { return .none }
            state.ffmpegSettings = FFmpegSettingsFeature.State(serverURL: state.serverURL)
            return .none

        case .ffmpegSettings:
            return .none

        case .searchIndexSettingsButtonTapped:
            guard state.user.isAdmin else { return .none }
            state.searchIndexSettings = SearchIndexSettingsFeature.State(serverURL: state.serverURL)
            return .none

        case .searchIndexSettings:
            return .none

        case .folderSizeSettingsButtonTapped:
            guard state.user.isAdmin else { return .none }
            state.folderSizeSettings = FolderSizeSettingsFeature.State(serverURL: state.serverURL)
            return .none

        case .folderSizeSettings:
            return .none

        case .activityLogButtonTapped:
            guard state.user.isAdmin else { return .none }
            state.activityLog = ActivityLogFeature.State(serverURL: state.serverURL)
            return .none

        case .activityLog:
            return .none

        case .trashSettingsButtonTapped:
            guard state.user.isAdmin else { return .none }
            state.trashSettings = TrashSettingsFeature.State(serverURL: state.serverURL)
            return .none

        case .trashSettings:
            return .none

        case .versionedFilesButtonTapped:
            guard state.user.isAdmin else { return .none }
            state.versionedFiles = VersionedFilesFeature.State(serverURL: state.serverURL)
            return .none

        case .versionedFiles:
            return .none

        case let .pendingSelectionChanged(category):
            state.pendingSelection = category
            return .none

        case let .adminPaneLeft(pane):
            switch pane {
            case .server: state.serverDetails = nil
            case .users: state.userManagement = nil
            case .thumbnails: state.thumbnailSettings = nil
            case .accessRules: state.accessRules = nil
            case .uploads: state.uploadSettings = nil
            case .searchIndex: state.searchIndexSettings = nil
            case .folderSize: state.folderSizeSettings = nil
            case .ffmpeg: state.ffmpegSettings = nil
            case .activity: state.activityLog = nil
            case .trash: state.trashSettings = nil
            case .versions: state.versionedFiles = nil
            case .serverTools: state.serverTools = nil
            }
            return .none

        case .offlineDownloadButtonTapped:
            state.offlineSelection = OfflineSelectionFeature.State(serverURL: state.serverURL)
            return .none

        case let .offlineSelection(.presented(.delegate(.confirmed(items)))):
            state.offlineSelection = nil
            return .send(.delegate(.startOfflineDownload(items)))

        case .offlineSelection(.presented(.delegate(.cancelled))):
            state.offlineSelection = nil
            return .none

        case .offlineSelection:
            return .none

        case .offlineManageButtonTapped:
            state.offlineManage = OfflineManageFeature.State()
            return .none

        case .offlineManage(.presented(.delegate(.changed))):
            return .merge(.send(.refreshOfflineSize), .send(.delegate(.offlineRootsRemoved)))

        case .offlineManage:
            return .none

        case .cancelOfflineDownloadTapped:
            return .send(.delegate(.cancelOfflineDownload))

        case .openDownloadQueueTapped:
            return .send(.delegate(.openDownloadQueue))

        case .resyncOfflineTapped:
            return .send(.delegate(.resyncOffline))

        case .removeOfflineTapped:
            state.removeOfflinePhase = .confirming
            return .none

        case .removeOfflineCancelled:
            state.removeOfflinePhase = .idle
            return .none

        case .removeOfflineConfirmed:
            state.removeOfflinePhase = .idle
            state.offlineSize = 0
            return .send(.delegate(.removeOfflineFiles))

        case .refreshOfflineSize:
            let offlineFileStore = offlineFileStore
            return .run { send in
                await send(.offlineSizeResponse(offlineFileStore.totalSizeBytes()))
            }
            .cancellable(id: CancelID.offlineSize, cancelInFlight: true)

        case let .offlineSizeResponse(size):
            state.offlineSize = size
            return .none

        case .tipJarButtonTapped:
            state.tipJar = TipJarFeature.State()
            return .none

        case let .pagesChanged(pages):
            state.pages = pages
            return .none

        case .tipJar(.presented(.delegate(.tipped))):
            state.tipJar = nil
            state.tipToast = L10n.TipJar.toastThanks
            return .none

        case .tipJar:
            return .none

        case .clientCertificateButtonTapped:
            guard let origin = ClientCertificateOrigin(url: state.serverURL) else { return .none }
            state.clientCertificate = ClientCertificateFeature.State(
                origin: origin,
                status: state.clientCertificateStatus
            )
            return .none

        case let .clientCertificateStatusLoaded(summary):
            state.clientCertificateStatus = summary.map(ClientCertificateFeature.Status.installed) ?? .empty
            return .none

        case let .clientCertificate(.presented(.delegate(.installed(summary)))):
            state.clientCertificateStatus = .installed(summary)
            return .none

        case .clientCertificate(.presented(.delegate(.removed))):
            state.clientCertificateStatus = .empty
            return .none

        case .clientCertificate, .uploadDefaults:
            return .none

        case .tipToastShown:
            state.tipToast = nil
            return .none

        case let .brandingResponse(.success(branding)):
            state.$branding.withLock { $0 = branding }
            return .none

        case .brandingResponse(.failure):
            return .none

        case let .serverFeaturesResponse(features):
            state.features = features
            guard features.isVolumeUsageEnabled else { return .none }
            let serverURL = state.serverURL
            let filesClient = filesClient
            return .run { send in
                guard let volumes = try? await filesClient.volumes(serverURL) else { return }
                await send(.volumesResponse(volumes))
            }
            .cancellable(id: CancelID.serverUsage, cancelInFlight: true)

        case let .volumesResponse(volumes):
            state.serverUsage = IdentifiedArray(
                volumes.map { VolumeUsage(volume: $0, usage: nil) },
                id: \.id, uniquingIDsWith: { first, _ in first }
            )
            let serverURL = state.serverURL
            let filesClient = filesClient
            return .merge(volumes.map { volume in
                .run { send in
                    try await send(.serverUsageResponse(
                        path: volume.path,
                        apiResult { try await filesClient.fetchUsage(serverURL, volume.path) }
                    ))
                }
            })
            .cancellable(id: CancelID.volumeUsage, cancelInFlight: false)

        case let .serverUsageResponse(path, .success(usage)):
            state.serverUsage[id: path]?.usage = usage
            return .none

        case .serverUsageResponse(_, .failure):
            return .none

        case .onAppear:
            let localDownloadStore = localDownloadStore
            let previewCacheStore = previewCacheStore
            let downloadScope = state.downloadScope
            let checkDownloads = Effect<Action>.run { send in
                let downloads = (try? localDownloadStore.list(downloadScope)) ?? []
                await send(.hasDownloadsResponse(!downloads.isEmpty))
                await send(.downloadsSizeResponse(downloads.reduce(0) { $0 + $1.size }))
            }
            let directoryCacheStore = directoryCacheStore
            let jsonCacheStore = jsonCacheStore
            let localThumbnailStore = localThumbnailStore
            let sizeScope = cacheScope.current()
            let checkCacheSize = Effect<Action>.run { send in
                await send(.cacheSizeResponse(Self.cacheSizeBytes(
                    scope: sizeScope, preview: previewCacheStore, directories: directoryCacheStore,
                    lists: jsonCacheStore,
                    uploadThumbnails: localThumbnailStore
                )))
            }
            let offlineFileStore = offlineFileStore
            let checkOfflineSize = Effect<Action>.run { send in
                await send(.offlineSizeResponse(offlineFileStore.totalSizeBytes()))
            }
            let clientCertificateClient = clientCertificateClient
            let certificateOrigin = ClientCertificateOrigin(url: state.serverURL)
            let checkClientCertificate = Effect<Action>.run { send in
                guard let certificateOrigin else { return }
                await send(.clientCertificateStatusLoaded(clientCertificateClient.summary(certificateOrigin)))
            }
            let loadUploadDefaults = Effect<Action>.send(.uploadDefaults(.onAppear))
            guard state.preferencesPhase != .loading else {
                return .merge(
                    checkDownloads,
                    checkCacheSize,
                    checkOfflineSize,
                    checkClientCertificate,
                    loadUploadDefaults
                )
            }
            state.preferencesPhase = .loading
            let serverURL = state.serverURL
            let filesClient = filesClient
            return .merge(
                loadSignInStatus(serverURL: serverURL),
                checkDownloads,
                checkCacheSize,
                checkOfflineSize,
                checkClientCertificate,
                loadUploadDefaults,
                .run { send in
                    try await send(.brandingResponse(apiResult { try await filesClient.fetchBranding(serverURL) }))
                },
                .run { send in
                    guard let features = try? await filesClient.serverFeatures(serverURL) else { return }
                    await send(.serverFeaturesResponse(features))
                },
                fetchPreferences(serverURL: serverURL)
            )

        case .loadPreferences:
            return fetchPreferences(serverURL: state.serverURL)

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

        case let .preferencesResponse(.success(preferences)):
            state.preferencesPhase = .loaded
            state.$preferences.withLock { $0.adopt(preferences) }
            return .none

        case let .preferencesResponse(.failure(error)):
            state.preferencesPhase = .failed(error.userMessage)
            return .none

        case let .setShowHiddenFiles(value):
            return .syncPreference(.showHiddenFiles, value, in: state.$preferences, serverURL: state.serverURL)

        case let .setShowThumbnails(value):
            return .syncPreference(.showThumbnails, value, in: state.$preferences, serverURL: state.serverURL)

        case .signOutButtonTapped:
            guard state.accountChange == .idle || state.accountChange == .failed else { return .none }
            state.accountChange = .confirmingSignOut
            return .none

        case .cancelSignOutTapped:
            switch state.accountChange {
            case .confirmingSignOut: state.accountChange = .idle
            case .signOutFailed: state.accountChange = .failed
            case .idle, .signingOut, .leaving, .failed: break
            }
            return .none

        case .confirmSignOutTapped:
            // Keep the confirmation sheet up: the parent moves `accountChange` on, which drives
            // the sheet's confirm spinner, and the whole authenticated scope (this sheet
            // with it) is torn down once sign out finishes.
            guard state.accountChange == .confirmingSignOut || state.accountChange == .signOutFailed else {
                return .none
            }
            return .send(.delegate(.signOutButtonTapped))

        case let .switchAccountTapped(id):
            // Tapping the already active account is a no op.
            guard state.accounts.first(where: { $0.id == id })?.isActive != true else { return .none }
            guard !state.hasUnsavedAdminChanges else {
                state.accountPendingSwitch = id
                return .none
            }
            return .send(.delegate(.switchAccount(id)))

        case .switchDiscardingChangesConfirmed:
            guard let id = state.accountPendingSwitch else { return .none }
            state.accountPendingSwitch = nil
            return .send(.delegate(.switchAccount(id)))

        case .switchDiscardingChangesCancelled:
            state.accountPendingSwitch = nil
            return .none

        case let .addAccountTapped(serverURL):
            return .send(.delegate(.addAccountRequested(on: serverURL)))

        case let .removeAccountTapped(account):
            state.accountPendingRemoval = account
            return .none

        case .removeAccountCancelled:
            state.accountPendingRemoval = nil
            return .none

        case .removeAccountConfirmed:
            guard let id = state.accountPendingRemoval?.id else { return .none }
            state.accountPendingRemoval = nil
            return .send(.delegate(.removeAccount(id)))

        case .removeAllDownloadsTapped:
            state.removeAllDownloadsPhase.ask()
            return .none

        case .removeAllDownloadsCancelled:
            state.removeAllDownloadsPhase.cancel()
            return .none

        case .removeAllDownloadsConfirmed:
            state.removeAllDownloadsPhase = .running
            let localDownloadStore = localDownloadStore
            let downloadScope = state.downloadScope
            return .run { send in
                // Best effort, matching the sign out flow's philosophy: one file
                // refusing to delete shouldn't block clearing the rest.
                let downloads = (try? localDownloadStore.list(downloadScope)) ?? []
                for download in downloads {
                    try? localDownloadStore.delete(download.url)
                }
                await send(.removeAllDownloadsResponse)
            }

        case .removeAllDownloadsResponse:
            state.removeAllDownloadsPhase = .idle
            state.hasDownloads = false
            state.downloadsSize = 0
            return .send(.delegate(.allDownloadsRemoved))

        case let .hasDownloadsResponse(hasDownloads):
            state.hasDownloads = hasDownloads
            return .none

        case let .downloadsSizeResponse(size):
            state.downloadsSize = size
            return .none

        case let .cacheSizeResponse(size):
            state.cacheSize = size
            return .none

        case .clearCacheTapped:
            state.clearCachePhase.ask()
            return .none

        case .clearCacheCancelled:
            state.clearCachePhase.cancel()
            return .none

        case .clearCacheConfirmed:
            state.clearCachePhase = .running
            let caches = RebuildableCaches.fromDependencies
            let scope = cacheScope.current()
            return .run { send in
                caches.clearAccount(scope)
                await send(.clearCacheResponse)
            }

        case .clearCacheResponse:
            state.clearCachePhase = .idle
            state.cacheSize = 0
            return .none

        case .delegate:
            return .none
        }
    }

    public var body: some ReducerOf<Self> {
        Scope(state: \.uploadDefaults, action: \.uploadDefaults) {
            UploadDefaultsFeature()
        }
        Reduce(core(into:action:))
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
        // Its own chain: one more `ifLet` on the one above is too much for the type checker.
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
