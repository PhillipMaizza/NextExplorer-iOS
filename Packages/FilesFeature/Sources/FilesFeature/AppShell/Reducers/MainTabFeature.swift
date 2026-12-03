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

    private enum CancelID { case connectivity }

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
            Reduce { state, action in
                switch action {
                case let .tabSelected(tab):
                    state.selectedTab = tab
                    switch tab {
                    case .trash: return Self.refreshTrashIfLoaded(state)
                    case .shared where state.shared.phase.hasLoaded:
                        return .send(.shared(.segmentChanged(state.shared.segment)))
                    default: return .none
                    }

                case .sharedWithMeRequested:
                    state.selectedTab = .shared
                    state.sharedBrowse.path.removeAll()
                    return .send(.shared(.segmentChanged(.withMe)))

                case .refreshSelectedTab where state.isBrowsingReceivedShare:
                    return .send(.sharedBrowse(.refreshVisibleFolder))

                case .newFolderRequested where state.isBrowsingReceivedShare:
                    return .send(.sharedBrowse(.newFolderInVisibleFolder))

                case .newFileRequested where state.isBrowsingReceivedShare:
                    return .send(.sharedBrowse(.newFileInVisibleFolder))

                case let .folderCommandRequested(command) where state.isBrowsingReceivedShare:
                    return .send(.sharedBrowse(.commandInVisibleFolder(command)))

                case .backRequested where state.isBrowsingReceivedShare:
                    return .send(.sharedBrowse(.goBack))

                case .forwardRequested where state.selectedTab == .shared && state.sharedBrowse.canGoForward:
                    return .send(.sharedBrowse(.goForward))

                case .enclosingFolderRequested where state.isBrowsingReceivedShare:
                    return .send(.sharedBrowse(.goToEnclosingFolder))

                case .refreshSelectedTab:
                    switch state.selectedTab {
                    case .browse: return .send(.browse(.refreshVisibleFolder))
                    case .favorites: return .send(.favorites(.refreshButtonTapped))
                    case .shared: return .send(.shared(.refreshRequested))
                    case .downloads: return .send(.downloads(.refreshButtonTapped))
                    case .settings: return .none
                    case .trash: return .send(.trash(.refreshPulled))
                    }

                case .newFolderRequested:
                    guard state.selectedTab == .browse else { return .none }
                    return .send(.browse(.newFolderInVisibleFolder))

                case .newFileRequested:
                    guard state.selectedTab == .browse else { return .none }
                    return .send(.browse(.newFileInVisibleFolder))

                case let .folderCommandRequested(command):
                    guard state.selectedTab == .browse else { return .none }
                    return .send(.browse(.commandInVisibleFolder(command)))

                case .backRequested:
                    switch state.selectedTab {
                    case .browse: return .send(.browse(.goBack))
                    case .favorites: return .send(.favorites(.goBack))
                    case .trash: return Self.trashFolderUp(state)
                    case .downloads: return .send(.downloads(.goBack))
                    case .shared, .settings: return .none
                    }

                case .forwardRequested:
                    switch state.selectedTab {
                    case .browse: return .send(.browse(.goForward))
                    case .favorites: return .send(.favorites(.goForward))
                    case .downloads: return .send(.downloads(.goForward))
                    case .shared, .settings, .trash: return .none
                    }

                case .closeInspectorRequested:
                    return Self.closeInspector(state)

                case .goToFolderPrompted:
                    state.macPrompt = .goToFolder
                    return .none

                case .goToFolderDismissed:
                    if state.macPrompt == .goToFolder {
                        state.macPrompt = nil
                    }
                    return .none

                case let .goToFolderRequested(rawPath):
                    state.macPrompt = nil
                    guard let path = Self.goToFolderPath(rawPath) else { return .none }
                    guard ReceivedShareSpace.shareRoot(of: path) == nil else {
                        return Self.open(path, title: (path as NSString).lastPathComponent, in: &state)
                    }
                    state.selectedTab = .browse
                    return .send(.browse(.goToPath(path)))

                case .spotlightToggled where state.macPrompt?.is(\.spotlight) == true:
                    state.macPrompt = nil
                    return .none

                case .spotlightToggled, .spotlightOpened:
                    if state.macPrompt?.is(\.spotlight) != true {
                        state.macPrompt = .spotlight(SpotlightFeature.State(
                            serverURL: state.browse.root.serverURL,
                            basePath: state.selectedTab == .browse ? state.browse.currentDirectoryPath : ""
                        ))
                    }
                    return .none

                case let .macPrompt(.presented(.spotlight(.delegate(.openResult(result))))):
                    state.macPrompt = nil
                    state.selectedTab = .browse
                    return .send(.browse(.navigateToItem(
                        folder: result.isDirectory ? result.id : result.path,
                        title: result.isDirectory ? result.name : result.enclosingFolderTitle,
                        revealing: result.isDirectory ? nil : result.id
                    )))

                case .macPrompt(.presented(.spotlight(.delegate(.closed)))):
                    state.macPrompt = nil
                    return .none

                case .macPrompt:
                    return .none

                case .enclosingFolderRequested:
                    switch state.selectedTab {
                    case .browse: return .send(.browse(.goToEnclosingFolder))
                    case .favorites: return .send(.favorites(.goToEnclosingFolder))
                    case .trash: return Self.trashFolderUp(state)
                    case .downloads: return .send(.downloads(.goBack))
                    case .shared, .settings: return .none
                    }

                case .sharedFilesArrived:
                    let urls = state.sharedFileInbox
                    guard !urls.isEmpty else { return .none }
                    state.$sharedFileInbox.withLock { $0 = [] }
                    state.selectedTab = .browse
                    return .send(.browse(.receiveSharedFiles(urls)))

                case let .browse(.delegate(.uploadRequested(files))),
                     let .sharedBrowse(.delegate(.uploadRequested(files))),
                     let .favorites(.delegate(.uploadRequested(files))),
                     let .downloads(.delegate(.uploadRequested(files))):
                    return .send(.uploads(.enqueue(files)))

                case let .browse(.delegate(.downloadRequested(items))),
                     let .shared(.delegate(.downloadRequested(items))),
                     let .sharedBrowse(.delegate(.downloadRequested(items))),
                     let .favorites(.delegate(.downloadRequested(items))),
                     let .downloads(.delegate(.downloadRequested(items))):
                    return .send(.downloadQueue(.enqueue(items)))

                case let .browse(.delegate(.saveRequested(requests))),
                     let .sharedBrowse(.delegate(.saveRequested(requests))),
                     let .favorites(.delegate(.saveRequested(requests))),
                     let .downloads(.delegate(.saveRequested(requests))):
                    return .send(.downloadQueue(.enqueueSaves(requests)))

                case .downloadQueue(.delegate(.itemSaved)):
                    return .merge(
                        .send(.downloads(.refreshButtonTapped)),
                        .send(.browse(.offlineAvailabilityChanged)),
                        .send(.sharedBrowse(.offlineAvailabilityChanged)),
                        .send(.favorites(.offlineAvailabilityChanged)),
                        .send(.downloads(.offlineAvailabilityChanged))
                    )

                case let .downloadQueue(.delegate(.queueFinished(summary))):
                    // Failures stay on the persistent failed bar with its own Retry.
                    guard summary.failedCount == 0, summary.savedCount > 0 else { return .none }
                    #if os(macOS)
                        // A Mac save lands where the user chose in Finder, not in a Downloads tab.
                        if let savedURL = summary.lastSavedURL {
                            state.lastSavedDownloadURL = savedURL
                            state.downloadToast = Self.macSavedMessage(
                                count: summary.savedCount,
                                lastSavedURL: savedURL
                            )
                            return .none
                        }
                    #endif
                    #if os(macOS)
                        state.downloadToast = summary.savedCount == 1
                            ? L10n.DownloadQueue.savedOne
                            : L10n.DownloadQueue.savedMany(summary.savedCount)
                    #endif
                    return .none

                case .openDownloadsTab:
                    state.downloadToast = nil
                    state.downloadQueue.isSheetPresented = false
                    state.selectedTab = .downloads
                    return .send(.downloads(.refreshButtonTapped))

                case .dismissDownloadToast:
                    state.downloadToast = nil
                    return .none

                case let .accountsSignedOut(names):
                    state.signedOutNotice = L10n.Error.accountsSignedOut(names.formatted(.list(type: .and)))
                    return .none

                case .signedOutNoticeDismissed:
                    state.signedOutNotice = nil
                    return .none

                case .signedOutAddAccountTapped:
                    state.signedOutNotice = nil
                    return .send(.delegate(.addAccountRequested(on: nil)))

                case let .uploads(.delegate(.queueFinished(summary))):
                    // Refetch only the folders an upload actually landed in, and only where they
                    // are on screen: `refreshDirectory` does nothing for a path nothing is showing.
                    var effects: [Effect<Action>] = []
                    for path in summary.changedPaths {
                        effects.append(.send(.browse(.refreshDirectory(path: path))))
                        effects.append(.send(.sharedBrowse(.refreshDirectory(path: path))))
                        effects.append(.send(.favorites(.refreshDirectory(path: path))))
                    }
                    // Failures are surfaced by the persistent failed bar (with its own Retry), so
                    // the toast is only the all succeeded confirmation.
                    if summary.failedCount == 0, summary.uploadedCount > 0 {
                        let message = summary.uploadedCount == 1
                            ? L10n.Uploads.complete
                            : L10n.Uploads.completeMany(summary.uploadedCount)
                        let alreadyThere = summary.lastDestination == state.visibleFolderPath
                        state.uploadToast = UploadToast(
                            message: message,
                            openDestination: alreadyThere ? nil : summary.lastDestination
                        )
                    }
                    if summary.uploadedCount > 0 {
                        effects.append(.send(.offline(.uploadsLanded(destinations: summary.changedPaths))))
                    }
                    return .merge(effects)

                case let .openUploadedLocation(destination):
                    state.uploadToast = nil
                    let title = destination.isEmpty
                        ? L10n.Browse.navigationTitle
                        : (destination as NSString).lastPathComponent
                    return Self.open(destination, title: title, in: &state)

                case .dismissUploadToast:
                    state.uploadToast = nil
                    return .none

                case .appBecameActive:
                    return .merge(
                        .send(.browse(.syncPathStack)),
                        .send(.sharedBrowse(.syncPathStack)),
                        .send(.favorites(.syncPathStack)),
                        .send(.uploads(.appResumed)),
                        .send(.settings(.loadPreferences)),
                        queueDeferredShares(state),
                        // Check the pinned folders for new files each time the app comes forward.
                        .send(.offline(.autoSync(force: false)))
                    )

                case .observeConnectivity:
                    // Runs once when this session's shell mounts. The progress is shared in memory and
                    // outlives the shell: a run cut off by a sign out leaves its last file name in it,
                    // which the next account must never see. No run of this session has started yet,
                    // so it is cleared whatever it says, then the pinned folders are checked.
                    state.$offlineProgress.withLock { $0 = OfflineDownloadProgress() }
                    // First value is the current state (ignored); refresh only on a real
                    // offline to online transition.
                    let connectivity = connectivity
                    let clientCertificateClient = clientCertificateClient
                    let certificateOrigin = ClientCertificateOrigin(url: state.browse.root.serverURL)
                    return .merge(
                        .send(.settings(.loadPreferences)),
                        .send(.offline(.autoSync(force: false))),
                        // Files the Share Extension kept while this account was not the open one.
                        queueDeferredShares(state),
                        // Loads this server's client certificate record off the main actor once, so
                        // the video views can check for it from memory when they open.
                        .run { _ in
                            if let certificateOrigin {
                                _ = await clientCertificateClient.summary(certificateOrigin)
                            }
                        },
                        .run { send in
                            var isPreviouslyOnline = true
                            for await online in connectivity.events() {
                                defer { isPreviouslyOnline = online }
                                if online, !isPreviouslyOnline {
                                    await send(.connectivityRestored)
                                }
                            }
                        }
                        .cancellable(id: CancelID.connectivity, cancelInFlight: true)
                    )

                case .connectivityRestored:
                    // Refresh every list tab (each is cancel in flight, so this is cheap) so no tab
                    // is left showing a stale offline copy after the connection returns. Both tabs
                    // that own a browse stack refresh their root and every pushed subfolder, matching
                    // `appBecameActive`; Favorites needs `syncPathStack` too or a folder pushed inside
                    // the Favorites tab keeps its "saved copy" banner after the connection is back.
                    return .merge(
                        .send(.browse(.syncPathStack)),
                        .send(.sharedBrowse(.syncPathStack)),
                        .send(.favorites(.refreshButtonTapped)),
                        .send(.favorites(.syncPathStack)),
                        .send(.shared(.refreshRequested)),
                        // Back online: pull any files added to pinned folders while offline.
                        .send(.offline(.autoSync(force: true))),
                        Self.refreshTrashIfLoaded(state)
                    )

                case .browse(.delegate(.favoritesChanged)),
                     .sharedBrowse(.delegate(.favoritesChanged)),
                     .favorites(.delegate(.favoritesChanged)),
                     .downloads(.delegate(.favoritesChanged)):
                    return .send(.favorites(.refreshButtonTapped))

                case .browse(.delegate(.openDownloadsTapped)),
                     .sharedBrowse(.delegate(.openDownloadsTapped)),
                     .favorites(.delegate(.openDownloadsTapped)):
                    state.selectedTab = .downloads
                    return .send(.downloads(.refreshButtonTapped))

                case .browse(.delegate(.openTrashTapped)),
                     .sharedBrowse(.delegate(.openTrashTapped)),
                     .favorites(.delegate(.openTrashTapped)),
                     .downloads(.delegate(.openTrashTapped)):
                    #if os(macOS)
                        // The Mac shows the trash as its sidebar section.
                        return .send(.tabSelected(.trash))
                    #else
                        state.selectedTab = .browse
                        return .send(.browse(.openTrash))
                    #endif

                case .trash(.delegate(.restored)):
                    return .send(.browse(.syncPathStack))

                case let .trash(.delegate(.openPath(path, title))):
                    return Self.open(path, title: title, in: &state)

                case .browse(.delegate(.openSharedWithMe)), .sharedBrowse(.delegate(.openSharedWithMe)):
                    return .send(.sharedWithMeRequested)

                case let .shared(.delegate(.openFolder(path, title))),
                     let .sharedBrowse(.delegate(.openOutsideShare(path, title))),
                     let .browse(.delegate(.openOutsideShare(path, title))):
                    return Self.open(path, title: title, in: &state)

                case .browse(.delegate(.launchFolderMissing)):
                    guard let missing = state.launchFolder else { return .none }
                    state.launchFolderNotice = L10n.Browse.launchFolderMissing(LaunchFolder.name(of: missing))
                    return LaunchFolder.save(
                        nil,
                        to: state.$launchFolder,
                        accountID: state.browse.root.cacheScope,
                        client: launchFolders
                    )

                case .browse(.delegate(.goToSharedTab)),
                     .sharedBrowse(.delegate(.goToSharedTab)),
                     .favorites(.delegate(.goToSharedTab)),
                     .downloads(.delegate(.goToSharedTab)):
                    state.selectedTab = .shared
                    state.shared.segment = .byMe
                    return .send(.shared(.refreshRequested))

                case .settings(.delegate(.signOutButtonTapped)):
                    return .send(.delegate(.signOutButtonTapped))

                case let .settings(.delegate(.switchAccount(id))):
                    return .send(.delegate(.switchAccount(id)))

                case let .settings(.delegate(.removeAccount(id))):
                    return .send(.delegate(.removeAccount(id)))

                case let .settings(.delegate(.requireSignInChanged(accountID, requireSignIn))):
                    return .send(.delegate(.requireSignInChanged(accountID: accountID, requireSignIn)))

                case let .settings(.delegate(.addAccountRequested(serverURL))):
                    return .send(.delegate(.addAccountRequested(on: serverURL)))

                case .settings(.delegate(.allDownloadsRemoved)):
                    state.downloads.downloads = []
                    return .none

                case let .settings(.delegate(.startOfflineDownload(items))):
                    return .send(.offline(.startDownload(items)))

                case .settings(.delegate(.cancelOfflineDownload)):
                    return .send(.offline(.cancelTapped))

                case .settings(.delegate(.openDownloadQueue)):
                    return .send(.downloadQueue(.barTapped))

                case .settings(.delegate(.resyncOffline)):
                    return .send(.offline(.resyncTapped))

                case .settings(.delegate(.removeOfflineFiles)):
                    return .send(.offline(.removeAllOfflineTapped))

                case .settings(.delegate(.offlineRootsRemoved)):
                    return .send(.offline(.pinnedRootsRemoved))

                case .recentFoldersCleared:
                    state.recentFolders = []
                    return .none

                case .browse, .sharedBrowse, .favorites, .shared, .downloads, .settings, .trash, .uploads,
                     .downloadQueue, .offline, .offlineManage, .delegate,
                     .deviceExportFinished, .deviceShareFinished:
                    return .none
                }
            }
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

    /// What a drained Save to Device queue does next: the Save to Files panel for staged files,
    /// otherwise a confirmation. The Mac saves where its panel said, so it has nothing to add.
    private static func finishDeviceSave(
        _ summary: DownloadQueueFeature.FinishSummary,
        state: inout State
    ) -> Effect<Action> {
        #if os(macOS)
            return .none
        #else
            if !summary.shareURLs.isEmpty {
                state.pendingShare = KeptFilesShare(urls: (state.pendingShare?.urls ?? []) + summary.shareURLs)
            }
            if !summary.exportURLs.isEmpty {
                state.pendingExportURLs += summary.exportURLs
            } else if summary.shareURLs.isEmpty, summary.failedCount == 0, summary.photosCount > 0 {
                state.downloadToast = L10n.DownloadQueue.savedToPhotos
            }
            return .none
        #endif
    }

    /// The trash changes behind the screen (deletes elsewhere, expiry, another device): a trash
    /// section already shown reads it again; one never opened loads when it first appears.
    /// Big files the Share Extension kept for the app, queued where they are: the upload sends them
    /// in resumable pieces like any file picked in the app, and deletes each one when it is done.
    func queueDeferredShares(_ state: State) -> Effect<Action> {
        let accountID = state.settings.uploadDefaults.accountID
        let shareUploads = shareUploads
        let uuid = uuid
        return .run { send in
            let kept = shareUploads.pendingDeferred(accountID)
            guard !kept.isEmpty else { return }
            await send(.uploads(.enqueue(kept.map {
                PendingUpload(
                    id: UUID(uuidString: $0.id) ?? uuid(), fileURL: $0.fileURL, fileName: $0.fileName,
                    destination: $0.destination
                )
            })))
        }
    }

    static func trashFolderUp(_ state: State) -> Effect<Action> {
        guard let folder = state.trash.folder else { return .none }
        return .send(.trash(.folder(folder.canGoUp ? .presented(.upTapped) : .dismiss)))
    }

    static func refreshTrashIfLoaded(_ state: State) -> Effect<Action> {
        state.trash.phase.hasLoaded ? .send(.trash(.refreshPulled)) : .none
    }

    static func open(_ path: String, title: String, in state: inout State) -> Effect<Action> {
        guard ReceivedShareSpace.shareRoot(of: path) != nil else {
            state.selectedTab = .browse
            return .send(.browse(.navigateToDirectory(path: path, title: title)))
        }
        state.selectedTab = .shared
        return .send(.sharedBrowse(.navigateToDirectory(path: path, title: title)))
    }

    /// As many as Finder's Recent Folders menu keeps by default.
    static let recentFoldersLimit = 10

    /// A typed Go to Folder path as the server names it, without surrounding slashes or spaces;
    /// `nil` when nothing is left.
    static func goToFolderPath(_ rawPath: String) -> String? {
        let path = rawPath.trimmingCharacters(in: CharacterSet(charactersIn: "/ ").union(.whitespacesAndNewlines))
        return path.isEmpty ? nil : path
    }
}

extension MainTabFeature.State {
    /// The Available Offline pill shows while a run works or after one failed.
    var isOfflineBarVisible: Bool {
        offlineProgress.phase.shouldShowOfflineBar
    }
}

extension OfflineDownloadProgress.Phase {
    /// The Available Offline pill shows while a run works or after one failed.
    var shouldShowOfflineBar: Bool {
        switch self {
        case .preparing, .downloading, .failed: true
        case .idle, .completed, .waitingForNetwork: false
        }
    }
}

extension MainTabFeature {
    static func closeInspector(_ state: State) -> Effect<Action> {
        switch state.selectedTab {
        case .browse:
            return .send(.browse(.commandInVisibleFolder(.closeInspector)))
        case .favorites:
            guard let id = state.favorites.path.ids.last else { return .send(.favorites(.infoDismissed)) }
            return .send(.favorites(.path(.element(id: id, action: .infoDismissed))))
        case .downloads:
            guard let id = state.downloads.path.ids.last else { return .send(.downloads(.tableSelectionChanged([]))) }
            return .send(.downloads(.path(.element(id: id, action: .infoDismissed))))
        case .shared:
            guard state.sharedBrowse.path.isEmpty
            else { return .send(.sharedBrowse(.commandInVisibleFolder(.closeInspector))) }
            return .send(.shared(.detailDismissed))
        case .settings, .trash:
            return .none
        }
    }
}

extension MainTabFeature.State {
    var canGoBack: Bool {
        switch selectedTab {
        case .browse: browse.canGoBackFromScreen
        case .favorites: favorites.canGoBack
        case .trash: trash.folder != nil
        case .shared: sharedBrowse.canGoBack
        case .downloads: downloads.canGoBack
        case .settings: false
        }
    }

    var canGoUp: Bool {
        switch selectedTab {
        case .browse: browse.trash == nil && browse.canGoBack
        case .favorites: favorites.canGoBack
        case .trash: trash.folder != nil
        case .shared: sharedBrowse.canGoBack
        case .downloads: downloads.canGoBack
        case .settings: false
        }
    }

    var isInspectorOpen: Bool {
        switch selectedTab {
        case .browse: browse.trash == nil && browse.visibleFolder.isInspectorOpen
        case .favorites: favorites.path.last.map(\.isInspectorOpen) ?? (favorites.infoItem != nil)
        case .downloads: downloads.path.last.map(\.isInspectorOpen) ?? (downloads.inspectedRowID != nil)
        case .shared: sharedBrowse.path.last.map(\.isInspectorOpen) ?? shared.isInspectorOpen
        case .settings, .trash: false
        }
    }

    var canGoForward: Bool {
        switch selectedTab {
        case .browse: browse.canGoForward
        case .favorites: favorites.canGoForward
        case .shared: sharedBrowse.canGoForward
        case .downloads: downloads.canGoForward
        case .settings, .trash: false
        }
    }
}

extension MainTabFeature.MacPrompt.State: Equatable {}
extension MainTabFeature.MacPrompt.Action: Sendable {}
