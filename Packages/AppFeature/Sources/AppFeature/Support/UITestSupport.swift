import CoreModels
import FilesSettings
#if DEBUG
    import AuthClient
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesClient
    import FilesFeature
    import Foundation
    import NetworkClient
    import SwiftUI
    #if os(iOS)
        import UIKit
    #elseif os(macOS)
        import AppKit
    #endif

    /// Wires a fully mocked, backend free dependency graph for XCUITest runs. The app target calls
    /// `AppFeature.prepareUITestDependencies` from its `init` before the root store is built, so the
    /// store lazily resolves against these prepared values instead of the live network clients.
    ///
    /// Everything is driven from the launch environment the test harness sets, so a single app binary
    /// covers every scenario:
    ///
    /// * `UITEST_MOCK=1`            enables the whole path (nothing below runs without it).
    /// * `UITEST_AUTH`             `loggedOut` (default) / `loggedIn` / `expired`.
    /// * `UITEST_SCENARIO`        `normal` (default) / `empty` / `error`.
    /// * `UITEST_OFFLINE_LAUNCH=1`  the server cannot be reached at all (`me` included), and the launch
    ///                                 finds what an earlier session kept: the root listing and `notes.txt`
    ///                                 pinned with its copy, as after closing the app at home and opening
    ///                                 it on a plane.
    /// * `UITEST_SEARCH_OFFLINE=1`  the search finds no server (`offline`), while browsing still works,
    ///                                 so a test can pin files first and then search without a connection.
    /// * `UITEST_DISABLE_ANIMATIONS=1` turns off UIKit animations and every SwiftUI animation
    ///                                 (`disablesAnimationsUnderUITest`), so no transition flakes a tap
    ///                                 or keeps XCUITest waiting for the app to idle.
    /// * `UITEST_ANIM_SPEED=<n>`      runs every CoreAnimation (UIKit + SwiftUI) at n× so transitions
    ///                                 still play but collapse in duration.
    /// * `UITEST_ORIENTATION=landscape`  rotates the window to landscape after launch. The iPhone Duo
    ///                                 simulator ignores `XCUIDevice` rotation; only foldables (and
    ///                                 media viewers) allow landscape, so elsewhere it is a no op.
    public enum UITestSupport {
        static var referenceDate: Date { UITestEnvironment.fixedNow ?? Date() }

        static let pinnedFileName = UITestFixture.File.notes.name
        static let legacyDownloadName = "legacy-report.pdf"

        static let shouldDisableAnimations: Bool = {
            let environment = ProcessInfo.processInfo.environment
            return environment[UITestEnvironment.mockKey] == UITestLaunchKey.on
                && environment[UITestEnvironment.disableAnimationsKey] == UITestLaunchKey.on
        }()

        /// Drops a transaction's animation when the launch asks for no animations. Nonisolated: SwiftUI
        /// calls it from whichever thread renders.
        nonisolated static func stripAnimations(_ transaction: inout Transaction) {
            guard shouldDisableAnimations else { return }
            transaction.animation = nil
            #if os(iOS)
                transaction.disablesAnimations = true
            #endif
        }

        /// A download folder holding one file an earlier version saved, so the tests can prove such files
        /// still list, open and delete. Held in memory: the sandbox folders stay untouched.
        static func legacyDownloadStore() -> LegacyDownloadStore {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(legacyDownloadName)
            FileManager.default.createFile(atPath: url.path, contents: Data("legacy".utf8))
            let downloads = LockIsolated([
                LocalDownload(
                    url: url,
                    fileName: legacyDownloadName,
                    size: 6,
                    modifiedDate: Date(timeIntervalSince1970: 1_700_000_000)
                ),
            ])
            return LegacyDownloadStore(
                save: { _, _, _ in throw CocoaError(.fileWriteUnknown) },
                list: { _ in downloads.value },
                delete: { url in downloads.withValue { $0.removeAll { $0.url == url } } },
                exists: { FileManager.default.fileExists(atPath: $0.path) },
                rename: { url, _ in url }
            )
        }

        static func seededOfflineStore() -> OfflineFileStore {
            let files = rootItems
                .filter { [UITestFixture.File.notes.name, UITestFixture.File.vacation.name].contains($0.name) }
            let folder = UITestFixture.Folder.documents
            let urls = Dictionary(uniqueKeysWithValues: files.compactMap { item in
                (try? galleryFile(for: item)).map { (item.name, $0) }
            })
            let metadata = Dictionary(uniqueKeysWithValues: files.map {
                ($0.name, OfflineCopyMetadata(dateModified: $0.dateModified, size: $0.size))
            })
            let folderSize = (MockBrowseTree.seed(now: UITestSupport.referenceDate)[folder.path] ?? [])
                .reduce(Int64.zero) { $0 + $1.size }
            let sizes = Dictionary(uniqueKeysWithValues: files.map { ($0.name, $0.size) })
                .merging([folder.path: folderSize]) { $1 }
            var offline = OfflineFileStore.inMemory(localURLs: urls, copyMetadata: metadata)
            offline.setPinnedRoots(
                files.map { OfflinePinnedRoot(path: $0.name, isDirectory: false) }
                    + [OfflinePinnedRoot(path: folder.path, isDirectory: true)]
            )
            let roots = offline.pinnedRoots
            offline.pinnedRootUsages = {
                roots().map { OfflinePinnedRootUsage(
                    root: $0,
                    sizeBytes: sizes[$0.path] ?? .zero,
                    copy: metadata[$0.path]
                ) }
            }
            return offline
        }

        /// No server to reach, and what an earlier session of the signed in account kept on the device.
        static func startOffline(_ dependencies: inout DependencyValues) {
            dependencies.authClient.me = { _ in throw AuthClientError.network("UITest offline launch") }
            dependencies.filesClient.browse = { _, _ in throw FilesClientError.offline }
            dependencies.filesClient.search = { _, _, _, _ in throw FilesClientError.offline }
            dependencies.filesClient.favorites = { _ in throw FilesClientError.offline }
            dependencies.filesClient.serverFeatures = { _ in throw FilesClientError.offline }

            let accountID = credentials().accountID
            dependencies.directoryCacheStore.bound(to: accountID).write(
                serverURL: serverURL,
                path: "",
                result: BrowseResult(items: rootItems, access: fullAccess, path: ""),
                etag: nil,
                fetchedAt: Date(timeIntervalSince1970: 1_700_000_000)
            )
            let copy = FileManager.default.temporaryDirectory.appendingPathComponent(pinnedFileName)
            FileManager.default.createFile(atPath: copy.path, contents: Data("Kept for the flight".utf8))
            let pinned = rootItems.first { $0.name == pinnedFileName }
            let offline = OfflineFileStore.inMemory(
                localURLs: [pinnedFileName: copy],
                copyMetadata: pinned.map {
                    [pinnedFileName: OfflineCopyMetadata(dateModified: $0.dateModified, size: $0.size)]
                } ?? [:]
            )
            offline.setPinnedRoots([OfflinePinnedRoot(path: pinnedFileName, isDirectory: false)])
            dependencies.offlineFileStore = offline
        }

        /// How long the hinge needs to unlock rotation on a foldable before landscape is requested.
        private static let orientationDelay: TimeInterval = 1

        /// Scales every window's layer time so both UIKit and SwiftUI animations finish near
        /// instantly, while their completion handlers and transition code still run. A no op unless
        /// `UITEST_MOCK=1` and a positive `UITEST_ANIM_SPEED` are set. Safe to call more than once.
        public static func applyAnimationSpeedIfNeeded(
            from environment: [String: String] = ProcessInfo.processInfo.environment
        ) {
            guard environment[UITestEnvironment.mockKey] == UITestLaunchKey.on,
                  let raw = environment[UITestLaunchKey.animationSpeed.rawValue],
                  let speed = Float(raw), speed > 0 else { return }
            // Called from the app's `onAppear` (via `DispatchQueue.main.async`) and the UI test
            // setup, both on the main thread; assert that so the main actor only UIKit access is
            // legal from this nonisolated helper.
            MainActor.assumeIsolated {
                // The waits between animation steps follow the same speed as the animations.
                DSMotion.speed = Double(speed)
                #if os(iOS)
                    for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
                        for window in scene.windows {
                            window.layer.speed = speed
                        }
                    }
                #elseif os(macOS)
                    for window in NSApp.windows {
                        window.contentView?.layer?.speed = speed
                    }
                #endif
            }
        }

        /// Called with `applyAnimationSpeedIfNeeded`; waits a moment so the hinge has already
        /// unlocked rotation on a foldable.
        public static func applyOrientationIfNeeded(
            from environment: [String: String] = ProcessInfo.processInfo.environment
        ) {
            #if os(iOS)
                guard environment[UITestEnvironment.mockKey] == UITestLaunchKey.on,
                      environment[UITestLaunchKey.orientation.rawValue] == UITestLaunchKey.landscape else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + orientationDelay) {
                    MainActor.assumeIsolated {
                        ActiveWindowScene.current?
                            .requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight)) { _ in }
                    }
                }
            #endif
        }

        static let serverURL = URL(string: "https://\(UITestFixture.Host.primary.rawValue)")!
        /// What `slowOperations` reports before it waits, and how long it waits (a cancel ends it sooner).
        static let heldProgress = 0.4
        static let heldSeconds = 600
        static let uploadSteps = 8
        static let uploadStepDelay: Duration = .milliseconds(400)
        /// Signing in as this name answers "the password is right, now send a code", so a UI test
        /// can drive the second factor page.
        static let secondFactorIdentifier = UITestFixture.Credential.secondFactorUser.rawValue
        /// Signing in as this name is refused as wrong credentials, so a UI test can drive the
        /// failure path.
        static let rejectedIdentifier = UITestFixture.Credential.rejectedUser.rawValue
        static let validCode = UITestFixture.Credential.validCode.rawValue
        static let validRecoveryCode = UITestFixture.Credential.recoveryCode.rawValue
        static let user = User(
            id: UITestFixture.SignedInAccount.id.rawValue,
            username: UITestFixture.SignedInAccount.username.rawValue,
            email: UITestFixture.SignedInAccount.email.rawValue,
            roles: [UserRole.admin]
        )

        enum Auth: String {
            case loggedOut
            case loggedIn
            case expired
            case locked
        }

        enum Scenario: String {
            case normal
            case empty
            case error
            /// Browse answers 401, tripping the mid session expiry path back to login.
            case sessionExpired
            /// Like `normal`, but the folder holds one file of every kind the gallery pages
            /// through, and text files read back `galleryNotesText`.
            case gallery
            /// Like `normal`, but a delete, copy or move reports 40 percent and then waits until it is cancelled, so
            /// the
            /// progress bar and its Cancel button stay on screen.
            case slowOperations
        }

        static func credentials(
            serverURL: URL = UITestSupport.serverURL,
            username: String = "phillip"
        ) -> SessionCredentials {
            SessionCredentials(
                serverBaseURL: serverURL,
                authMode: .local,
                cookieName: AuthClientConfiguration.CookieName.local,
                cookieValue: "uitest-cookie",
                cookieDomain: serverURL.host ?? UITestFixture.Host.primary.rawValue,
                cookiePath: "/",
                isCookieSecure: true,
                expiresAt: nil,
                username: username
            )
        }

        private static let accountNames = ["phillip", "maria", "alex", "sam"]

        static func authClient(_ auth: Auth, expiry: LockIsolated<Bool> = LockIsolated(false)) -> AuthClient {
            var client = AuthClient.previewValue
            // A stateful account set so the multiserver switcher behaves for real in UI tests:
            // adding a server appends a row, switching/removing update the active account.
            let count = ProcessInfo.processInfo.environment[UITestLaunchKey.accountCount.rawValue]
                .flatMap(Int.init) ?? 1
            let seed = auth == .loggedOut
                ? []
                : Self.accountNames.prefix(max(1, count)).map { credentials(username: $0) }
            let sessions = LockIsolated(StoredSessions(sessions: seed, activeID: seed.first?.accountID))
            client.me = { _ in
                if expiry.value {
                    throw AuthClientError.sessionExpired
                }
                guard let name = sessions.value.active?.username, name != user.username else { return user }
                return User(id: name, username: name, email: nil, roles: [])
            }
            installLoginMocks(into: &client, sessions: sessions)
            client.fetchStatus = { _ in AuthStatus(localEnabled: true, oidcEnabled: true) }
            installSessionListMocks(into: &client, sessions: sessions)
            switch auth {
            case .loggedOut:
                client.restoreSession = { nil }
            case .loggedIn:
                client.restoreSession = { sessions.value.active }
            case .expired:
                client.restoreSession = { sessions.value.active }
                client.me = { _ in throw AuthClientError.sessionExpired }
            case .locked:
                if let id = sessions.value.activeID {
                    sessions.withValue { $0.setRequireSignIn(RequireSignIn(), id: id) }
                }
                client.restoreSession = { sessions.value.active }
            }
            return client
        }

        private static func installLoginMocks(into client: inout AuthClient, sessions: LockIsolated<StoredSessions>) {
            client.login = { serverURL, identifier, _ in
                if identifier == secondFactorIdentifier {
                    throw AuthClientError.secondFactorRequired
                }
                if identifier == rejectedIdentifier {
                    throw AuthClientError.invalidCredentials
                }
                sessions.withValue { $0.upsert(credentials(serverURL: serverURL, username: identifier)) }
                return identifier == user.username ? user : User(id: identifier, username: identifier, email: nil)
            }
            client.loginTOTP = { serverURL, code in
                guard code == validCode || code == validRecoveryCode else {
                    throw AuthClientError.invalidCode
                }
                sessions.withValue { $0.upsert(credentials(serverURL: serverURL, username: secondFactorIdentifier)) }
                return user
            }
            client.loginOIDC = { serverURL, _ in
                sessions.withValue { $0.upsert(credentials(serverURL: serverURL, username: user.username)) }
                return user
            }
        }

        private static func installSessionListMocks(
            into client: inout AuthClient,
            sessions: LockIsolated<StoredSessions>
        ) {
            client.listSessions = { sessions.value.sessions }
            client.listSessionsOrThrow = { sessions.value.sessions }
            client.activeAccountID = { sessions.value.activeID }
            client.switchAccount = { id in
                sessions.withValue { stored -> SessionCredentials? in
                    guard stored.session(id: id) != nil else { return nil }
                    stored.activeID = id
                    return stored.active
                }
            }
            client.removeAccount = { id in
                sessions.withValue { stored -> SessionCredentials? in
                    stored.remove(id: id)
                    return stored.active
                }
            }
            client.clearActiveSession = {
                sessions.withValue { stored -> SessionCredentials? in
                    guard let active = stored.active else { return nil }
                    stored.remove(id: active.accountID)
                    return stored.active
                }
            }
            client.clearAllSessions = { sessions.setValue(StoredSessions()) }
            client.lockSessions = { shouldLock in sessions.withValue { $0.lock(where: shouldLock) } }
            client.setRequireSignIn = { id, requireSignIn in
                sessions.withValue { $0.setRequireSignIn(requireSignIn, id: id) }
            }
            client.setProfile = { id, displayName, isAdmin in
                sessions.withValue { $0.setProfile(displayName: displayName, isAdmin: isAdmin, id: id) }
            }
        }

        static func filesClient(_ scenario: Scenario, expiry: LockIsolated<Bool> = LockIsolated(false)) -> FilesClient {
            var client = FilesClient.previewValue
            switch scenario {
            case .normal, .gallery, .slowOperations:
                installTreeMocks(into: &client, scenario: scenario)
            case .empty:
                empty([.browse, .search, .favorites, .shares], in: &client)
            case .error:
                fail([.browse, .search], in: &client)
            case .sessionExpired:
                client.browse = { _, _ in
                    expiry.setValue(true)
                    throw FilesClientError.sessionExpired
                }
            }
            return client
        }

        /// The message every injected network failure carries.
        static let injectedFailure = "UITest injected failure"
        static let notFound = FilesClientError.server(statusCode: HTTPStatus.notFound.rawValue)
        static let trashRetentionDays = 30

        static let fullAccess = FileAccess(
            canRead: true, canWrite: true, canUpload: true, canDelete: true, canShare: true, canDownload: true
        )

        static var rootItems: [FileItem] {
            MockBrowseTree.seed(now: UITestSupport.referenceDate)[""] ?? []
        }
    }
#endif
