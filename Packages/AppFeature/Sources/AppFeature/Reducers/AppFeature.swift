import AppStorageKeys
import AuthClient
import AuthFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesFeature
import FilesSettings
import FilesSupport
import FilesTransfers
import Foundation
import NetworkClient
import ShareUploads
import SwiftUI
import TipJarFeature

@Reducer
public struct AppFeature {
    @Reducer
    public enum Destination {
        case loading
        case unauthenticated(LoginFormFeature)
        case authenticated(AuthenticatedFeature)
        case locked(LockFeature)

        @CasePathable
        @dynamicMemberLookup
        public enum CaseScope: ComposableArchitecture._CaseScopeProtocol {
            case loading
            case unauthenticated(StoreOf<LoginFormFeature>)
            case authenticated(StoreOf<AuthenticatedFeature>)
            case locked(StoreOf<LockFeature>)
        }
    }

    @ObservableState
    public struct State: Equatable {
        public var destination: Destination.State
        @Presents var addAccount: LoginFormFeature.State?
        @Presents var tipJar: TipJarFeature.State?
        /// An account the add account sheet just signed in, adopted once the sheet has fully
        /// dismissed (`addAccountSheetDismissed`).
        var pendingAddedAccount: AddedAccount?
        /// The folder of a tapped upload notification, waiting for its account's tabs to be up.
        var pendingUploadFolder: PendingUploadFolder?
        /// `true` only when the current authenticated session was reached by the user tapping
        /// the login button this launch: drives `AppView`'s zoom-from-the-button presentation.
        /// A restored/optimistic session (cold launch) leaves this `false` so the app just
        /// cross-fades in behind the splash instead.
        var didAuthenticateFromLogin = false
        /// Tripped by `apiResult` (FolderPickerFeature) the moment any authenticated request
        /// answers 401. Watched by `AppView`, which sends `sessionExpiryDetected`.
        @Shared(.inMemory(SessionExpiry.sharedKey)) var sessionDidExpire = false
        /// Cleared on every sign out so a staged copy/move never carries across into a
        /// different account's session.
        @Shared(.inMemory(FileClipboard.sharedKey)) var fileClipboard: FileClipboard?
        @Shared(.inMemory(FileUndoEntry.sharedKey)) var fileUndoStack: [FileUndoEntry] = []
        @Shared(.inMemory(FileUndoEntry.redoSharedKey)) var fileRedoStack: [FileUndoEntry] = []
        @Shared(.inMemory(UserPreferences.sharedKey)) var preferences = UserPreferences()
        @Shared(.inMemory(SharedFileInbox.sharedKey)) var sharedFileInbox: [URL] = []
        /// The signed-in account's downloads scope (server + user id), so each account's saved
        /// files stay in their own folder. Set when a session is confirmed, cleared on sign out
        /// and expiry. Read by `BrowseFeature`/`OfflineTabFeature`/`SettingsFeature`.
        @Shared(.inMemory(DownloadAccountScope.sharedKey)) var downloadScope = ""
        /// Every signed-in account, for the Settings switcher. Rebuilt after any account change.
        @Shared(.inMemory(AccountSummary.sharedKey)) var accounts: [AccountSummary] = []
        var splashPhase = SplashPhase.covering
        @Shared(.appStorage(AppStorageKeys.hasSeenSplash)) var hasSeenSplash = false
        var leftAt: Date?
        var expiredAccounts: [AccountSummary] = []
        var returnAccountID: String?

        public init(destination: Destination.State = .loading) {
            self.destination = destination
            if hasSeenSplash {
                splashPhase = .gone
            }
        }

        mutating func clearAccountSharedState() {
            $fileClipboard.withLock { $0 = nil }
            $fileUndoStack.withLock { $0 = [] }
            $fileRedoStack.withLock { $0 = [] }
            $preferences.withLock { $0 = UserPreferences() }
            @Shared(.inMemory(Branding.sharedKey)) var branding = Branding()
            $branding.withLock { $0 = Branding() }
        }

        var currentAccountID: String? {
            guard case let .authenticated(authenticated) = destination else { return nil }
            return authenticated.accountID
        }

        var shouldCoverWhenInactive: Bool {
            guard case .authenticated = destination else { return false }
            return accounts.contains { $0.requireSignIn != nil }
        }

        func coversScreen(in scenePhase: ScenePhase) -> Bool {
            #if os(iOS)
                scenePhase != .active && shouldCoverWhenInactive
            #else
                false
            #endif
        }

        var currentServerURL: URL? {
            guard case let .authenticated(authenticated) = destination else { return nil }
            return authenticated.serverURL
        }
    }

    public enum Action {
        case onAppear
        case splashExitStarted
        case splashFinished
        /// The stored session, and the saved files folder recorded for its account (read with it, so
        /// the account's files list before `me` answers, or with no connection at all).
        case sessionRestoreResponse(SessionCredentials?, recordedDownloadScope: String? = nil)
        /// The saved files folder recorded for the account, read before `me` answers (or offline,
        /// when it never does).
        case recordedDownloadScopeLoaded(scope: String, accountID: String)
        case sessionValidationResponse(Result<User, AuthClientError>, SessionCredentials)
        case sessionExpiryDetected
        /// The server confirmed the session of this account is rejected, so it is torn down unless
        /// the active account changed in the meantime.
        case sessionExpiryConfirmed(accountID: String)
        case activeAccountTornDown(SessionCredentials?, expired: AccountSummary?)
        case activateAccount(SessionCredentials)
        case accountsRefreshed([AccountSummary])
        case addAccount(PresentationAction<LoginFormFeature.Action>)
        case addAccountSheetDismissed
        case tipJarRequested
        case scenePhaseChanged(ScenePhase)
        case tipJar(PresentationAction<TipJarFeature.Action>)
        case incomingFiles([URL])
        case uploadNotificationButtonTapped(UploadNotificationTaps.Tap)
        case appLeft
        case appReturned
        case lockShown(AccountSummary)
        case accountsLocked([SessionCredentials])
        case lockedAccountSignedOut(SessionCredentials?)
        case destination(Destination.Action)
    }

    struct AddedAccount: Equatable {
        let user: User
        let serverURL: URL
    }

    @Dependency(\.authClient) var authClient
    @Dependency(\.thumbnailCache) var thumbnailCache
    @Dependency(\.offlineFileStore) var offlineFileStore
    @Dependency(\.localDownloadStore) var localDownloadStore
    @Dependency(\.cacheScope) var cacheScope
    @Dependency(\.pendingAccountWipes) var pendingAccountWipes
    @Dependency(\.sessionScratchStore) var sessionScratchStore
    @Dependency(\.clientCertificateClient) var clientCertificateClient
    @Dependency(\.uploadDefaults) var uploadDefaults
    @Dependency(\.launchFolders) var launchFolders
    @Dependency(\.shareUploads) var shareUploads
    @Dependency(\.date) var date
    @Dependency(\.backgroundObservers) var backgroundObservers
    @Dependency(\.mainWindow) var mainWindow
    private enum ObserverID { case tipTransactions, uploadNotificationTaps }

    public init() {}

    var accountCacheWipe: AccountCacheWipe {
        .fromDependencies
    }

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            let accountID = state.currentAccountID
            let effect = Scope(state: \State.destination, action: \Action.Cases.destination) {
                Destination.body
            }
            .ignoringLateActions { state, action in
                guard case let .destination(child) = action else { return false }
                return !state.destination.accepts(child)
            }
            ._reduce(into: &state, action: action)
            guard let accountID else { return effect }
            return effect.cancellable(id: AccountWork(accountID: accountID))
        }

        Reduce { state, action in
            switch action {
            case .onAppear:
                let authClient = authClient
                let localDownloadStore = localDownloadStore
                let accountCacheWipe = accountCacheWipe
                let observers = backgroundObservers
                return .merge(
                    .run { send in
                        let locked = await (try? authClient.lockSessions { $0.requireSignIn != nil }) ?? []
                        let credentials = await authClient.restoreSession().map { restored in
                            restored.requireSignIn == nil ? restored : restored.locked
                        }
                        let scope = credentials.flatMap { localDownloadStore.ownerScope($0.accountID) }
                        await send(.sessionRestoreResponse(credentials, recordedDownloadScope: scope))
                        await Self.endLockedSessions(locked, authClient: authClient, accountCacheWipe: accountCacheWipe)
                    },
                    .run { _ in await observers.tipTransactions() }
                        .cancellable(id: ObserverID.tipTransactions, cancelInFlight: true),
                    .run { send in
                        for await tap in observers.uploadNotificationTaps() {
                            await send(.uploadNotificationButtonTapped(tap))
                        }
                    }
                    .cancellable(id: ObserverID.uploadNotificationTaps, cancelInFlight: true)
                )

            case .splashExitStarted:
                state.splashPhase = .exiting
                return .none

            case .splashFinished:
                state.splashPhase = .gone
                state.$hasSeenSplash.withLock { $0 = true }
                return .none

            case let .sessionRestoreResponse(credentials, recordedScope):
                return restoreSession(&state, credentials: credentials, recordedScope: recordedScope)

            case let .sessionValidationResponse(.success(user), credentials):
                return validated(&state, user: user, credentials: credentials)

            case let .sessionValidationResponse(.failure(error), credentials):
                // Only a real auth rejection tears down the optimistic session; a network
                // hiccup or a non-auth server error leaves it in place for the next request
                // to sort out.
                guard credentials.accountID == state.currentAccountID, error.isSessionRejection else {
                    return .none
                }
                // The active account is invalid: drop it and fall through to whatever account
                // remains (or the login screen when it was the last one).
                return tearDownExpired(state, accountID: credentials.accountID)

            case .sessionExpiryDetected:
                state.clearSessionExpiry()
                guard let accountID = state.currentAccountID,
                      let serverURL = state.currentServerURL else { return .none }
                // Any request that answers 401 raises this flag, including late ones from an account
                // that was already left, so the server is asked about the current account first.
                let authClient = authClient
                return .run { send in
                    do {
                        _ = try await authClient.me(serverURL)
                    } catch let error as AuthClientError where error.isSessionRejection {
                        await send(.sessionExpiryConfirmed(accountID: accountID))
                    } catch {}
                }

            case let .sessionExpiryConfirmed(accountID):
                guard accountID == state.currentAccountID else { return .none }
                return tearDownExpired(state, accountID: accountID)

            case let .activeAccountTornDown(next, expired):
                state.clearAccountSharedState()
                if let next {
                    if let expired {
                        state.expiredAccounts.append(expired)
                    }
                    // Another account is still signed in: switch to it rather than dropping the
                    // user out to the login screen.
                    return .send(.activateAccount(next))
                }
                // Last account gone: full teardown to the login screen.
                // The session ran out; nobody chose to leave, so the client certificate the user
                // installed stays and the login screen can still reach the server.
                return teardownToLogin(&state, removesClientCertificates: false, endedSession: expired)

            case let .activateAccount(credentials):
                return activate(&state, credentials: credentials)

            case let .recordedDownloadScopeLoaded(scope, accountID):
                // Only for the account still active, and never over the scope `me` confirmed.
                guard accountID == state.currentAccountID, state.downloadScope.isEmpty else { return .none }
                state.$downloadScope.withLock { $0 = scope }
                return .none

            case let .accountsRefreshed(accounts):
                state.$accounts.withLock { $0 = accounts }
                return .none

            case let .destination(.unauthenticated(.delegate(.authenticated(user, serverURL)))):
                return signedInFromLogin(&state, user: user, serverURL: serverURL)

            case let .destination(.authenticated(.delegate(.addAccountRequested(serverURL)))):
                return presentAddAccount(&state, on: serverURL)

            case let .destination(.authenticated(.delegate(.activeAccountChanged(credentials)))):
                guard let credentials else {
                    // The last account was signed out.
                    return teardownToLogin(&state, removesClientCertificates: true)
                }
                // Removing a non-active account leaves the active one unchanged: just refresh the
                // switcher list, keep the UI where it is.
                // While Add Account is open its certificate has no stored session yet, so pruning
                // waits for the sheet (`addAccountSheetDismissed`).
                let prune = state.addAccount == nil ? pruneClientCertificates() : .none
                if credentials.accountID == state.currentAccountID {
                    return .merge(refreshAccounts, prune, finishAccountWipes)
                }
                // Switched accounts (or signed the active one out and fell through to the next):
                // mount the new account without clearing caches, so both accounts' caches survive.
                return .merge(.send(.activateAccount(credentials)), prune)

            case let .destination(.authenticated(.mainTab(.delegate(.requireSignInChanged(accountID, requireSignIn))))):
                let authClient = authClient
                return .concatenate(
                    .run { send in
                        do {
                            try await authClient.setRequireSignIn(accountID, requireSignIn)
                        } catch {
                            await send(.destination(.authenticated(.mainTab(.saveFailed))))
                        }
                    },
                    refreshAccounts
                )

            case .appLeft, .appReturned, .lockShown, .accountsLocked, .lockedAccountSignedOut,
                 .destination(.locked(.delegate)):
                return reduceLock(into: &state, action: action)

            case let .addAccount(.presented(.delegate(.switchAccountRequested(accountID)))):
                return switchFromAddAccount(to: accountID, state: &state)

            case let .addAccount(.presented(.delegate(.authenticated(user, serverURL)))):
                let accountID = SessionCredentials.accountID(serverURL: serverURL, username: user.username)
                if let existing = state.accounts.first(where: { $0.id == accountID }) {
                    return refuseAddedAccount(existing, returningTo: state.accounts.first(where: \.isActive)?.id)
                }
                // Remounting the app while the sheet was still dismissing left the sheet's
                // presentation container over the new tree, swallowing every tap. Dismiss first,
                // adopt from `addAccountSheetDismissed`.
                state.pendingAddedAccount = AddedAccount(user: user, serverURL: serverURL)
                state.addAccount = nil
                return .none

            case let .incomingFiles(urls):
                let files = urls.filter(\.isFileURL)
                guard !files.isEmpty else { return .none }
                state.$sharedFileInbox.withLock { $0.append(contentsOf: files) }
                // Signed in: hand them over now. Otherwise the tab shell drains the inbox on mount.
                guard case .authenticated = state.destination else { return .none }
                return .send(.destination(.authenticated(.mainTab(.sharedFilesReceived))))

            case .tipJarRequested:
                let mainWindow = mainWindow
                let bringWindowForward = Effect<Action>.run { _ in
                    await mainWindow.activateAndBringForward()
                }
                guard case .authenticated = state.destination else {
                    state.tipJar = TipJarFeature.State()
                    return bringWindowForward
                }
                return .merge(
                    .send(.destination(.authenticated(.mainTab(.settings(.tipJarButtonTapped))))),
                    bringWindowForward
                )

            case let .scenePhaseChanged(phase):
                guard phase == .active else { return .none }
                let observers = backgroundObservers
                return .run { _ in await observers.sceneBecameActive() }

            case .tipJar(.presented(.delegate(.tipped))):
                state.tipJar = nil
                guard case .authenticated = state.destination else { return .none }
                return .send(.destination(.authenticated(.mainTab(.settings(.tipThanked)))))

            case .addAccountSheetDismissed:
                return adoptAddedAccount(&state)

            // UploadFolderRouting opens the folder of a tapped notification.
            case .uploadNotificationButtonTapped, .destination, .tipJar, .addAccount:
                return .none
            }
        }
        .ifLet(\.$addAccount, action: \.addAccount) {
            LoginFormFeature()
        }
        .ifLet(\.$tipJar, action: \.tipJar) {
            TipJarFeature()
        }
        .onChange(of: \.currentAccountID) { leftAccountID, _ in
            Reduce { _, _ in
                leftAccountID.map { .cancel(id: AccountWork(accountID: $0)) } ?? .none
            }
        }

        UploadFolderRouting()
    }
}

extension AppFeature.Destination.State: Equatable {}
