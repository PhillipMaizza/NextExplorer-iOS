import ComposableArchitecture
import CoreModels
import Foundation
import Localization
import NetworkClient
import ShareUploads

@Reducer
public struct MainTabFeature {
    /// The Mac window prompt on screen: the Go to Folder dialog or the search panel (⌘K), never both.
    @Reducer
    public enum MacPrompt {
        case goToFolder
        case spotlight(SpotlightFeature)
    }

    public enum Tab: Equatable, Hashable, Sendable {
        /// `trash` is a sidebar section on iPad and the Mac; a phone reaches the trash from the Browse root.
        case browse, favorites, shared, downloads, settings, trash
    }

    /// The "Upload complete" toast shown app wide once the queue drains. `openDestination` is
    /// the folder to jump to when the user taps "Open": `nil` hides that button (they're
    /// already looking at it, or nothing succeeded).
    public struct UploadToast: Equatable, Sendable {
        public var message: String
        public var openDestination: String?
    }

    @ObservableState
    public struct State: Equatable {
        public var selectedTab: Tab = .browse
        @Presents public var macPrompt: MacPrompt.State?
        /// Folders opened in Browse this session, newest first, for the Mac's Go ▸ Recent
        /// Folders and Dock menu. Session state, so it never outlives a sign out or an account
        /// switch.
        public var recentFolders: [String] = []
        public var browse: BrowseTabFeature.State
        public var sharedBrowse: BrowseTabFeature.State
        public var favorites: FavoritesFeature.State
        public var shared: SharedFeature.State
        public var downloads = OfflineTabFeature.State()
        public var settings: SettingsFeature.State
        /// The trash as a sidebar section (iPad, Mac). Kept in memory only, so it ends with the session.
        public var trash: TrashFeature.State
        public var uploads: UploadsFeature.State
        public var downloadQueue: DownloadQueueFeature.State
        /// The offline download engine, a session lifetime sibling so its long running download
        /// effect survives the user leaving the Settings screen that started it.
        public var offline: OfflineDownloadsFeature.State
        /// What the Offline tab lists: every pinned file and folder with its size.
        public var offlineManage = OfflineManageFeature.State()
        /// Shared offline progress, reset when a fresh session mounts so a previous account's
        /// finished run never lingers on the new account's Settings screen.
        @Shared(.inMemory(OfflineDownloadProgress.sharedKey)) public var offlineProgress = OfflineDownloadProgress()
        /// A run stored new files while another section was on screen: the Offline tab and sidebar row
        /// show a dot until Offline is opened. Held in memory, so it ends with the session.
        public var hasUnseenOfflineFiles = false
        @Shared(.inMemory(SharedFileInbox.sharedKey)) public var sharedFileInbox: [URL] = []
        public var uploadToast: UploadToast?
        /// The "saved to Downloads" confirmation once the download queue drains.
        public var downloadToast: String?
        public var signedOutNotice: String?
        @Shared(.inMemory(LaunchFolder.sharedKey)) public var launchFolder: String?
        public var launchFolderNotice: String?
        /// iPhone and iPad: staged files waiting for the Save to Files panel.
        public var pendingExportURLs: [URL] = []
        var pendingShare: KeptFilesShare?
        #if os(macOS)
            /// Where the last Mac save landed, revealed by the confirmation's Show in Finder.
            public var lastSavedDownloadURL: URL?
        #endif

        public init(serverURL: URL, user: User, launchFolder: String? = nil) {
            browse = BrowseTabFeature.State(serverURL: serverURL, isAdmin: user.isAdmin, launchFolder: launchFolder)
            sharedBrowse = BrowseTabFeature.State(serverURL: serverURL, isAdmin: user.isAdmin, showsRoot: false)
            favorites = FavoritesFeature.State(serverURL: serverURL)
            downloads = OfflineTabFeature.State(serverURL: serverURL)
            shared = SharedFeature.State(serverURL: serverURL)
            settings = SettingsFeature.State(serverURL: serverURL, user: user)
            trash = TrashFeature.State(serverURL: serverURL)
            uploads = UploadsFeature.State(serverURL: serverURL)
            downloadQueue = DownloadQueueFeature.State(serverURL: serverURL)
            offline = OfflineDownloadsFeature.State(serverURL: serverURL)
            $launchFolder.withLock { $0 = launchFolder }
        }

        /// The tab bar's selection: the phone has no Trash tab, so a sidebar selection carried into
        /// compact width shows Browse.
        public var phoneTab: Tab {
            selectedTab == .trash ? .browse : selectedTab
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
            case .favorites: favorites.path.last?.failureGuide
            case .downloads, .settings, .trash: nil
            }
        }
    }

    public enum Action: Sendable {
        case tabSelected(Tab)
        case sharedWithMeRequested
        /// Mac menu bar commands: refresh whatever the selected tab shows, and create a folder
        /// in the visible Browse folder (only while Browse is the selected tab).
        case refreshSelectedTab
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
        /// Mac ⌘K: opens the search panel, or closes it.
        case spotlightToggled
        /// Opens the panel, or leaves it open; the toolbar icons send it so a repeated tap never closes it.
        case spotlightOpened
        case macPrompt(PresentationAction<MacPrompt.Action>)
        case recentFoldersCleared
        /// Sent when the scene becomes active again after being backgrounded: `BrowseTabFeature`
        /// refetches the current folder and every pushed subfolder, since `BrowseFeature.onAppear`
        /// deliberately no ops once a folder already has items loaded.
        case appBecameActive
        /// Long lived subscription to reachability, started once from the view's `.task`.
        case observeConnectivity
        /// Drains `SharedFileInbox` into an upload review on the Browse tab.
        case sharedFilesArrived
        /// The connection came back: refresh the list tabs so their offline "saved copy"
        /// banners clear and they show live data without a manual pull.
        case connectivityRestored
        case browse(BrowseTabFeature.Action)
        case sharedBrowse(BrowseTabFeature.Action)
        case favorites(FavoritesFeature.Action)
        case shared(SharedFeature.Action)
        case downloads(OfflineTabFeature.Action)
        case settings(SettingsFeature.Action)
        case trash(TrashFeature.Action)
        case uploads(UploadsFeature.Action)
        case downloadQueue(DownloadQueueFeature.Action)
        case offline(OfflineDownloadsFeature.Action)
        case offlineManage(OfflineManageFeature.Action)
        case openUploadedLocation(String)
        case dismissUploadToast
        case openDownloadsTab
        case dismissDownloadToast
        case accountsSignedOut([String])
        case signedOutNoticeDismissed
        case signedOutAddAccountTapped
        /// The Save to Files panel closed; `didSave` is false when the user cancelled it.
        case deviceExportFinished(didSave: Bool)
        case deviceShareFinished
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case signOutButtonTapped
            /// Multiserver account switcher (Settings): activate, remove, or add another account.
            case switchAccount(String)
            case removeAccount(String)
            case addAccountRequested(on: URL?)
            case requireSignInChanged(accountID: String, RequireSignIn?)
        }
    }

    @Dependency(\.connectivity) var connectivity
    @Dependency(\.deviceSaver) var deviceSaver
    @Dependency(\.shareUploads) var shareUploads
    @Dependency(\.launchFolders) var launchFolders
    @Dependency(\.uuid) var uuid
    @Dependency(\.clientCertificateClient) var clientCertificateClient

    enum CancelID { case connectivity }

    public init() {}

    /// The Mac builds one split view per section, and a section's folder stack writes an empty
    /// path back as it is torn down. That pop is not the user's (Back only works on screen), so it
    /// is dropped and the open folder survives a trip through another section.
    static func isSectionTeardownPop(_ action: Action, selectedTab: Tab) -> Bool {
        #if os(macOS)
            switch action {
            case .browse(.path(.popFrom)): selectedTab != .browse
            case .sharedBrowse(.path(.popFrom)): selectedTab != .shared
            case .favorites(.path(.popFrom)): selectedTab != .favorites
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
            Scope(state: \.uploads, action: \.uploads) {
                UploadsFeature()
            }
            Scope(state: \.downloadQueue, action: \.downloadQueue) {
                DownloadQueueFeature()
            }
            Scope(state: \.offline, action: \.offline) {
                OfflineDownloadsFeature()
            }
            Scope(state: \.offlineManage, action: \.offlineManage) {
                OfflineManageFeature()
            }
            Reduce(reduceMainTab)
            Reduce<State, Action> { state, action -> Effect<Action> in
                switch action {
                case let .downloadQueue(.delegate(.queueFinished(summary))):
                    return Self.finishDeviceSave(summary, state: &state)
                case .tabSelected(.downloads), .offline(.prepared), .offline(.completed),
                     .offline(.waitingForNetwork), .offline(.failed),
                     .offline(.unpinFinished):
                    if case .offline(.completed) = action,
                       state.selectedTab != .downloads,
                       state.offlineProgress.filesDone > 0
                    {
                        state.hasUnseenOfflineFiles = true
                    }
                    // The Offline tab lists what is pinned, which these change after it first appeared.
                    return .send(.offlineManage(.onAppear))
                case .offlineManage(.delegate(.changed)):
                    return .merge(
                        .send(.offline(.pinnedRootsRemoved)),
                        .send(.browse(.offlineAvailabilityChanged)),
                        .send(.sharedBrowse(.offlineAvailabilityChanged)),
                        .send(.favorites(.offlineAvailabilityChanged)),
                        .send(.downloads(.offlineAvailabilityChanged))
                    )
                case let .deviceExportFinished(didSave):
                    let staged = state.pendingExportURLs
                    state.pendingExportURLs = []
                    deviceSaver.discard(staged)
                    if didSave {
                        state.downloadToast = L10n.DownloadQueue.savedToDevice
                    }
                    return .none
                case .deviceShareFinished:
                    deviceSaver.discard(state.pendingShare?.urls ?? [])
                    state.pendingShare = nil
                    return .none
                case let .browse(.delegate(.offlinePinRequested(items))),
                     let .sharedBrowse(.delegate(.offlinePinRequested(items))),
                     let .favorites(.delegate(.offlinePinRequested(items))),
                     let .downloads(.delegate(.offlinePinRequested(items))):
                    return .send(.offline(.startDownload(items)))
                case let .browse(.delegate(.offlineUnpinRequested(path))),
                     let .sharedBrowse(.delegate(.offlineUnpinRequested(path))),
                     let .favorites(.delegate(.offlineUnpinRequested(path))),
                     let .downloads(.delegate(.offlineUnpinRequested(path))):
                    return .send(.offline(.unpinTapped(path: path)))
                default:
                    return .none
                }
            }
            #if os(macOS)
                Reduce { state, action in
                    Self.syncSections(after: action, in: state)
                }
            #endif
        }
        .ifLet(\.$macPrompt, action: \.macPrompt)
        .onChange(of: \.selectedTab) { _, tab in
            Reduce { state, _ in
                // However Offline was reached (a tap, a menu, a toast), its new files are now seen.
                if tab == .downloads {
                    state.hasUnseenOfflineFiles = false
                }
                return .none
            }
        }
        .onChange(of: \.browse.currentDirectoryPath) { _, path in
            Reduce { state, _ in
                guard !path.isEmpty, ReceivedShareSpace.shareRoot(of: path) == nil else { return .none }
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
