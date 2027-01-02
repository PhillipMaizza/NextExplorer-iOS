import ComposableArchitecture
import CoreModels
import FilesSettings
import FilesShared
import FilesSpotlight
import FilesSupport
import FilesTransfers
import FilesTrash
import Foundation
import Localization
import NetworkClient
import ShareUploads

@Reducer
public struct MainTabFeature {
    /// The Mac window prompt on screen: the Go to Folder dialog or the search panel (⌘K), never both.
    @Reducer
    public enum MacPrompt {
        case goToFolder(GoToFolderFeature)
        case spotlight(SpotlightFeature)

        @CasePathable
        @dynamicMemberLookup
        public enum CaseScope: ComposableArchitecture._CaseScopeProtocol {
            case goToFolder(StoreOf<GoToFolderFeature>)
            case spotlight(StoreOf<SpotlightFeature>)
        }
    }

    public enum Tab: Equatable, Hashable, Sendable {
        /// `trash` is a sidebar section on iPad and the Mac; a phone reaches the trash from the Browse root.
        case browse, favorites, shared, downloads, settings, trash

        var onPhone: Self {
            switch self {
            case .trash: .browse
            case .browse, .favorites, .shared, .downloads, .settings: self
            }
        }
    }

    @ObservableState
    public struct State: Equatable {
        var selectedTab: Tab = .browse
        @Presents var macPrompt: MacPrompt.State?
        /// Folders opened in Browse this session, newest first, for the Mac's Go ▸ Recent
        /// Folders and Dock menu. Session state, so it never outlives a sign out or an account
        /// switch.
        public var recentFolders: [String] = []
        public var browse: BrowseTabFeature.State
        var sharedBrowse: BrowseTabFeature.State
        var favorites: FavoritesFeature.State
        var shared: SharedFeature.State
        var downloads = OfflineTabFeature.State()
        public var settings: SettingsFeature.State
        /// The trash as a sidebar section (iPad, Mac). Kept in memory only, so it ends with the session.
        public var trash: TrashFeature.State
        var session: SessionLifecycleFeature.State
        var uploads: UploadsFeature.State
        var transfers = TransfersFeature.State()
        public var downloadQueue: DownloadQueueFeature.State
        /// The offline download engine, a session lifetime sibling so its long running download
        /// effect survives the user leaving the Settings screen that started it.
        var offline: OfflineDownloadsFeature.State
        var offlineManage = OfflineManageFeature.State()
        /// Shared offline progress, reset when a fresh session mounts so a previous account's
        /// finished run never lingers on the new account's Settings screen.
        @Shared(.inMemory(OfflineDownloadProgress.sharedKey)) var offlineProgress = OfflineDownloadProgress()
        /// A run stored new files while another section was on screen: the Offline tab and sidebar row
        /// show how many until Offline is opened. Held in memory, so it ends with the session.
        var unseenOfflineFiles = 0
        @Shared(.inMemory(SharedFileInbox.sharedKey)) var sharedFileInbox: [URL] = []
        var signedOutAccounts: [AccountSummary] = []
        public var saveFailedNotice: String?
        @Shared(.lostShareUploads) var lostShareUploads
        @Shared(.inMemory(LaunchFolder.sharedKey)) var launchFolder: String?
        var launchFolderChoice = LaunchFolderFeature.State()
        @Shared(.inMemory(AccountRole.isAdminSharedKey)) var isAdmin = false

        public init(serverURL: URL, user: User, launchFolder: String? = nil) {
            browse = BrowseTabFeature.State(serverURL: serverURL, isAdmin: user.isAdmin, launchFolder: launchFolder)
            sharedBrowse = BrowseTabFeature.State(serverURL: serverURL, isAdmin: user.isAdmin, showsRoot: false)
            favorites = FavoritesFeature.State(serverURL: serverURL)
            downloads = OfflineTabFeature.State(serverURL: serverURL)
            shared = SharedFeature.State(serverURL: serverURL)
            settings = SettingsFeature.State(serverURL: serverURL, user: user)
            trash = TrashFeature.State(serverURL: serverURL)
            session = SessionLifecycleFeature.State(serverURL: serverURL)
            uploads = UploadsFeature.State(serverURL: serverURL)
            downloadQueue = DownloadQueueFeature.State(serverURL: serverURL)
            offline = OfflineDownloadsFeature.State(serverURL: serverURL)
            $launchFolder.withLock { $0 = launchFolder }
        }

        /// The tab bar's selection: the phone has no Trash tab, so a sidebar selection carried into
        /// compact width shows Browse.
        var phoneTab: Tab {
            selectedTab.onPhone
        }

        /// An upload or download the user started is still running, so quitting would stop it.
        /// Offline sync is left out: it resumes on its own.
        public var hasTransfersInFlight: Bool {
            uploads.isActive || downloadQueue.isActive
        }

        /// The folder currently on screen in the Browse tab (root or the deepest pushed
        /// subfolder).
        var currentBrowseDirectory: String {
            browse.path.last?.directoryPath ?? browse.root.directoryPath
        }

        var isBrowsingReceivedShare: Bool {
            selectedTab == .shared && !sharedBrowse.path.isEmpty
        }

        var visibleFolderPath: String? {
            switch selectedTab {
            case .browse: currentBrowseDirectory
            case .shared: sharedBrowse.path.last?.directoryPath
            case .favorites, .downloads, .settings, .trash: nil
            }
        }

        var visibleFailureGuide: ListGuide? {
            switch selectedTab {
            case .browse: browse.visibleFolder.failureGuide
            case .shared: sharedBrowse.path.last?.failureGuide
            case .favorites: favorites.stack.path.last?.failureGuide
            case .downloads, .settings, .trash: nil
            }
        }
    }

    public enum Action: Sendable {
        case tabSelected(Tab)
        case sharedWithMeRequested
        /// Mac menu bar commands: refresh whatever the selected tab shows, and create a folder
        /// in the visible Browse folder (only while Browse is the selected tab).
        case refreshMenuButtonTapped
        case newFolderRequested
        case newFileRequested
        /// iPad Edit menu: cut, copy, paste, delete or select all in the visible Browse folder.
        case folderCommandRequested(BrowseTabFeature.FolderCommand)
        /// Mac Go menu: Back (⌘[), Enclosing Folder (⌘↑), Forward (⌘]) and Go to Folder (⇧⌘G).
        case backRequested
        case enclosingFolderRequested
        case forwardRequested
        case closeInspectorRequested
        case goToFolderPrompted
        case goToFolderDismissed
        case goToFolderRequested(String)
        case spotlightToggled
        /// Opens the panel, or leaves it open; the toolbar icons send it so a repeated tap never closes it.
        case spotlightOpened
        case macPrompt(PresentationAction<MacPrompt.Action>)
        case recentFoldersCleared
        case task
        case userChanged(User)
        /// Drains `SharedFileInbox` into an upload review on the Browse tab.
        case sharedFilesReceived
        case browse(BrowseTabFeature.Action)
        case sharedBrowse(BrowseTabFeature.Action)
        case favorites(FavoritesFeature.Action)
        case shared(SharedFeature.Action)
        case downloads(OfflineTabFeature.Action)
        case settings(SettingsFeature.Action)
        case trash(TrashFeature.Action)
        case session(SessionLifecycleFeature.Action)
        case uploads(UploadsFeature.Action)
        case downloadQueue(DownloadQueueFeature.Action)
        case offline(OfflineDownloadsFeature.Action)
        case offlineManage(OfflineManageFeature.Action)
        case launchFolderChoice(LaunchFolderFeature.Action)
        case transfers(TransfersFeature.Action)
        case titleBarDoubleClicked
        case accountsSignedOut([AccountSummary])
        case signedOutNoticeDismissed
        case saveFailed
        case saveFailedNoticeDismissed
        case signedOutSignInButtonTapped
        case transferSignInButtonTapped
        case addCertificateRequested
        case certificateReviewRequested
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case started
            case signOutButtonTapped
            case switchAccount(String)
            case removeAccount(String)
            case addAccountRequested(on: URL?)
            case requireSignInChanged(accountID: String, RequireSignIn?)
        }
    }

    @Dependency(\.shareUploads) var shareUploads
    @Dependency(\.uuid) var uuid
    #if os(macOS)
        @Dependency(\.transferNotifications) var transferNotifications
        @Dependency(\.window) var window
    #endif

    public init() {}

    /// The Mac builds one split view per section, and a section's folder stack writes an empty
    /// path back as it is torn down. That pop is not the user's (Back only works on screen), so it
    /// is dropped and the open folder survives a trip through another section.
    static func isSectionTeardownPop(_ action: Action, selectedTab: Tab) -> Bool {
        #if os(macOS)
            switch action {
            case .browse(.path(.popFrom)): selectedTab != .browse
            case .sharedBrowse(.path(.popFrom)): selectedTab != .shared
            case .favorites(.stack(.path(.popFrom))): selectedTab != .favorites
            default: false
            }
        #else
            false
        #endif
    }

    public var body: some ReducerOf<Self> {
        // Combined so the Recent Folders `onChange` also sees navigation done inside Browse.
        CombineReducers {
            let browse = Scope<State, Action, BrowseTabFeature>(state: \.browse, action: \.browse) {
                BrowseTabFeature()
            }
            let favorites = Scope<State, Action, FavoritesFeature>(state: \.favorites, action: \.favorites) {
                FavoritesFeature()
            }
            let sharedBrowse = Scope<State, Action, BrowseTabFeature>(state: \.sharedBrowse, action: \.sharedBrowse) {
                BrowseTabFeature()
            }
            Reduce { state, action in
                guard !Self.isSectionTeardownPop(action, selectedTab: state.selectedTab) else { return .none }
                return .merge(
                    browse._reduce(into: &state, action: action),
                    favorites._reduce(into: &state, action: action),
                    sharedBrowse._reduce(into: &state, action: action)
                )
            }
            Scope(state: \.shared, action: \.shared) {
                SharedFeature()
            }
            Scope(state: \.downloads, action: \.downloads) {
                OfflineTabFeature()
            }
            Scope(state: \.settings, action: \.settings) {
                SettingsFeature()
            }
            Scope(state: \.trash, action: \.trash) {
                TrashFeature()
            }
            Scope(state: \.session, action: \.session) {
                SessionLifecycleFeature()
            }
            Scope(state: \.uploads, action: \.uploads) {
                UploadsFeature()
            }
            Scope(state: \.downloadQueue, action: \.downloadQueue) {
                DownloadQueueFeature()
            }
            Scope(state: \.offline, action: \.offline) {
                OfflineDownloadsFeature()
            }
            Scope(state: \.transfers, action: \.transfers) {
                TransfersFeature()
            }
            Scope(state: \.offlineManage, action: \.offlineManage) {
                OfflineManageFeature()
            }
            Scope(state: \.launchFolderChoice, action: \.launchFolderChoice) {
                LaunchFolderFeature()
            }
            Reduce(reduceMainTab)
            Reduce(reduceOfflineAndDeviceSave)
            #if os(macOS)
                Reduce { _, action in
                    Self.syncSections(after: action)
                }
            #endif
        }
        .ifLet(\.$macPrompt, action: \.macPrompt)
        .onChange(of: \.selectedTab) { _, tab in
            Reduce { state, _ in
                // However Offline was reached (a tap, a menu, a toast), its new files are now seen.
                if tab == .downloads {
                    state.unseenOfflineFiles = 0
                }
                return .none
            }
        }
        .onChange(of: \.uploads.isActive) { _, _ in
            Reduce { _, _ in .send(.transfers(.queueActivityChanged(.uploads))) }
        }
        .onChange(of: { $0.downloadQueue.isActive || $0.offlineProgress.isActive }) { _, _ in
            Reduce { _, _ in .send(.transfers(.queueActivityChanged(.downloads))) }
        }
        #if os(macOS)
        .onChange(of: \.uploads.remainingCount) { old, new in
            Reduce { state, _ in uploadsNotification(state, old: old, new: new) }
        }
        .onChange(of: \.downloadQueue.remainingCount) { old, new in
            Reduce { state, _ in downloadsNotification(state, old: old, new: new) }
        }
        #endif
        .onChange(of: \.browse.currentDirectoryPath) { _, path in
            Reduce { state, _ in
                guard !path.isEmpty, PersonalSpace.receivedShareRoot(of: path) == nil else { return .none }
                state.recentFolders.removeAll { $0 == path }
                state.recentFolders.insert(path, at: 0)
                state.recentFolders = Array(state.recentFolders.prefix(Self.recentFoldersLimit))
                return .none
            }
        }
    }
}

extension MainTabFeature.MacPrompt.State: Equatable {}
extension MainTabFeature.MacPrompt.Action: Sendable {}
