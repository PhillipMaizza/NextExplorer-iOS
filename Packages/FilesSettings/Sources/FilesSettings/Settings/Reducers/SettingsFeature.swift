import AppStorageKeys
import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesServerSettings
import FilesSupport
import FolderPickerFeature
import Foundation
import Localization
import NetworkClient
import ShareUploads
import TipJarFeature

/// Account info, the two `user_settings` preferences that affect anything this app has
/// built (`showHiddenFiles`, `showThumbnails`, see `UserPreferences`), and sign out.
/// The sign out network call itself is owned by the parent (`AuthenticatedFeature`,
/// which already holds `authClient`); this only surfaces the confirmed tap and
/// displays whatever `accountChange` the parent drives back down.
@Reducer
public struct SettingsFeature {
    @ObservableState
    public struct State: Equatable {
        var serverURL: URL
        public var user: User
        public var account = AccountSwitcherFeature.State()

        public enum AccountPanel: Equatable, Sendable {
            case closed
            case accounts
            case addAccount

            public var isOpen: Bool {
                self != .closed
            }
        }

        enum AccountChange: Equatable, Sendable {
            case idle
            case confirmingSignOut
            case signingOut
            case leaving
            case switching
            /// Set by the parent when a sign out, removal or switch could not read the stored
            /// accounts, so the screen says why nothing happened; cleared when the next one starts.
            case failed
            case signOutFailed

            var afterFailing: Self {
                switch self {
                case .signingOut: .signOutFailed
                case .idle, .confirmingSignOut, .leaving, .switching, .failed, .signOutFailed: .failed
                }
            }

            var afterClearingFailure: Self {
                switch self {
                case .failed, .switching: .idle
                case .signOutFailed: .confirmingSignOut
                case .idle, .confirmingSignOut, .signingOut, .leaving: self
                }
            }
        }

        var pendingSelection: SettingsCategory?
        var prompt: Prompt?
        var savingBeforeLeaving: Leaving?

        enum Leaving: Equatable, Sendable {
            case back(from: SettingsCategory)
            case open(SettingsCategory, from: SettingsCategory)

            var category: SettingsCategory {
                switch self {
                case let .back(from: category), let .open(_, from: category): category
                }
            }
        }

        public enum Prompt: Equatable, Sendable {
            case discardChanges
            case licenses
        }

        @Shared(.appStorage(AppStorageKeys.macSettingsPane)) var macCategory = SettingsCategory.appearance
        var windowOwnerAccountID: String?

        @Presents public var tipJar: TipJarFeature.State?
        public var uploadDefaults: UploadDefaultsFeature.State
        var security: AccountSecurityFeature.State
        var admin: AdminSettingsFeature.State
        var offline: OfflineSettingsFeature.State
        var storage = LocalStorageFeature.State()
        var serverInfo: ServerInfoFeature.State
        var filePreferences: FilePreferencesFeature.State
        /// Server branding, fetched on appear and shared with `ServerDetailsFeature` so an
        /// admin's edit there is reflected in the server row the moment it saves.
        @Shared(.inMemory(Branding.sharedKey)) public var branding = Branding()
        @Shared(.inMemory(LaunchFolder.sharedKey)) var launchFolder: String?
        /// Shared with `BrowseFeature` under the same in memory key, so toggling
        /// SampleName.showHiddenFiles here is reflected immediately in an already open folder.
        @Shared(.inMemory(UserPreferences.sharedKey)) public var preferences = UserPreferences()
        /// Current account's downloads scope, so the size/existence checks count only this
        /// account's files. Shared with `BrowseFeature`/`OfflineTabFeature` under one key.
        @Shared(.inMemory(DownloadAccountScope.sharedKey)) var downloadScope = ""
        /// Every signed in account for the multiserver switcher, published by `AppFeature`. The
        /// actual switch / remove / add work is owned upstream (it needs `authClient`); this only
        /// renders the list and emits intent.
        @Shared(.inMemory(AccountSummary.sharedKey)) var accounts: [AccountSummary] = []
        /// The section pages open over the root (General, Display, ...). Held here rather than in
        /// the view so the open page survives the tab bar rebuilding its views.
        var pages: [SettingsPage] = []
        public internal(set) var categoryPath: [SettingsCategory] = []

        /// Offline is one row (Download Files for Offline Use) until something is downloaded or a
        /// run is showing its progress; only then does it earn a page of its own. Until then its
        /// menu row opens the picker straight away.
        var isOfflineOnItsOwnPage: Bool {
            offline.offlineSize > 0 || offlineProgress.phase != .idle
        }

        /// Live offline download progress, published by the session lifetime engine so this screen
        /// reflects a run started here even after the user navigated away and back.
        @Shared(.inMemory(OfflineDownloadProgress.sharedKey)) var offlineProgress = OfflineDownloadProgress()

        public init(serverURL: URL, user: User) {
            self.serverURL = serverURL
            self.user = user
            security = AccountSecurityFeature.State(
                serverURL: serverURL,
                accountID: Self.accountID(serverURL: serverURL, username: user.username)
            )
            offline = OfflineSettingsFeature.State(serverURL: serverURL)
            serverInfo = ServerInfoFeature.State(serverURL: serverURL)
            filePreferences = FilePreferencesFeature.State(
                serverURL: serverURL,
                accountID: Self.accountID(serverURL: serverURL, username: user.username)
            )
            admin = AdminSettingsFeature.State(serverURL: serverURL, isAdmin: user.isAdmin, userID: user.id)
            uploadDefaults = UploadDefaultsFeature.State(
                serverURL: serverURL,
                accountID: Self.accountID(serverURL: serverURL, username: user.username)
            )
        }
    }

    public enum Action: Sendable {
        case onAppear
        case pagesChanged([SettingsPage])
        case clientCertificateRequested
        case serverCertificateRequested
        case accountSettingsButtonTapped
        case categoryPathChanged([SettingsCategory])
        case macCategorySelected(SettingsCategory)
        case categoryLeft(SettingsCategory)
        case selectionDiscardConfirmed
        case selectionSaveConfirmed
        case leaveSaveConfirmed(SettingsCategory)
        case selectionDiscardCancelled
        case discardPromptRequested
        case licensesButtonTapped
        case promptDismissed(State.Prompt)
        case macWindowAppeared
        case macWindowDisappeared
        case tipJarButtonTapped
        case userChanged(User)
        case tipJar(PresentationAction<TipJarFeature.Action>)
        case uploadDefaults(UploadDefaultsFeature.Action)
        case serverInfo(ServerInfoFeature.Action)
        case preferences(FilePreferencesFeature.Action)
        case storage(LocalStorageFeature.Action)
        case offline(OfflineSettingsFeature.Action)
        case security(AccountSecurityFeature.Action)
        case account(AccountSwitcherFeature.Action)
        case admin(AdminSettingsFeature.Action)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case signOutButtonTapped
            /// Every local download was just deleted: `MainTabFeature` clears the
            /// Downloads tab's list without waiting for it to rescan the (now empty) disk.
            case allDownloadsRemoved
            case downloadsRemovalFailed
            /// Multiserver switcher intent, handled upstream where `authClient` lives.
            case switchAccount(String)
            case removeAccount(String)
            case addAccountRequested(on: URL?)
            case requireSignInChanged(accountID: String, RequireSignIn?)
            /// Offline download intent, handled by the session lifetime `OfflineDownloadsFeature`
            /// engine that `MainTabFeature` owns (Settings is torn down on a tab switch; the engine
            /// is not).
            case offline(OfflineSettingsFeature.Action.Delegate)
        }
    }

    @Dependency(\.filesClient) var filesClient

    public init() {}

    public var body: some ReducerOf<Self> {
        Scope(state: \.uploadDefaults, action: \.uploadDefaults) {
            UploadDefaultsFeature()
        }
        Scope(state: \.serverInfo, action: \.serverInfo) {
            ServerInfoFeature()
        }
        Scope(state: \.filePreferences, action: \.preferences) {
            FilePreferencesFeature()
        }
        Scope(state: \.storage, action: \.storage) {
            LocalStorageFeature()
        }
        Scope(state: \.offline, action: \.offline) {
            OfflineSettingsFeature()
        }
        Scope(state: \.security, action: \.security) {
            AccountSecurityFeature()
        }
        Scope(state: \.account, action: \.account) {
            AccountSwitcherFeature()
        }
        Scope(state: \.admin, action: \.admin) {
            AdminSettingsFeature()
        }
        Reduce(reduceSavingBeforeLeaving)
        Reduce(reduceSettings)
            .ifLet(\.$tipJar, action: \.tipJar) {
                TipJarFeature()
            }
    }
}
