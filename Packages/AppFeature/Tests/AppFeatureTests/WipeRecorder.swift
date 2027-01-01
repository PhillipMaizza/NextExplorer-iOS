@testable import AppFeature
import AuthClient
import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
@testable import FilesServerSettings
import FilesSettings
import FilesSupport
import Foundation
import NetworkClient
import ShareUploads
import Testing
import TestUtils

/// Records, in order, every store wipe and session teardown the app performs, so a test can assert
/// exactly what was wiped and when. Each store's closures only append an event: nothing is wiped.
final class WipeRecorder: Sendable {
    enum Event: Equatable, Sendable {
        case sessionsCleared
        case sessionsListed
        case directoryCacheCleared
        case jsonCacheCleared
        case previewCacheCleared
        case thumbnailMemoryCleared
        case offlineFilesCleared
        case uploadThumbnailsCleared
        case scratchPurged(SessionScratchStore.Scope)
        case certificatesKept(Set<ClientCertificateOrigin>)
        case directoryAccountCleared(String)
        case jsonAccountCleared(String)
        case previewAccountCleared(String)
        case offlineAccountCleared(String)
        case uploadThumbnailsAccountCleared(String)
        case uploadDefaultsRetained(Set<String>)
        case shareUploadsKept(Set<String>)
        case activeSessionCleared
        case accountRemoved(String)
        case pendingAdded(String)
        case pendingRemoved(String)
    }

    enum ScopeCall: Equatable, Sendable {
        case set(String)
        case markWiped(String)
        case markEveryAccountWiped
    }

    static func accountWipe(_ accountID: String) -> [Event] {
        [
            .thumbnailMemoryCleared,
            .directoryAccountCleared(accountID),
            .jsonAccountCleared(accountID),
            .previewAccountCleared(accountID),
            .offlineAccountCleared(accountID),
            .uploadThumbnailsAccountCleared(accountID),
        ]
    }

    static let lastSignOutCredentialWipe: [Event] = prune(origins: [], accounts: [])

    /// What the full teardown to the login screen wipes, in order.
    static let fullTeardown: [Event] = [
        .sessionsCleared,
        .thumbnailMemoryCleared,
        .directoryCacheCleared,
        .jsonCacheCleared,
        .previewCacheCleared,
        .uploadThumbnailsCleared,
        .offlineFilesCleared,
        .scratchPurged(.everything),
    ]

    /// What pruning leaves behind once the accounts that remain are known: the certificates of their
    /// servers, their upload defaults and their pending share uploads.
    static func prune(origins: Set<ClientCertificateOrigin>, accounts: Set<String>) -> [Event] {
        [.certificatesKept(origins), .uploadDefaultsRetained(accounts), .shareUploadsKept(accounts)]
    }

    let events = LockIsolated<[Event]>([])
    let scopeCalls = LockIsolated<[ScopeCall]>([])

    func record(_ event: Event) {
        events.withValue { $0.append(event) }
    }

    func install(into values: inout DependencyValues) {
        values.authClient.clearAllSessions = { self.record(.sessionsCleared) }
        values.directoryCacheStore.clearAll = { self.record(.directoryCacheCleared) }
        values.directoryCacheStore.clearScope = { self.record(.directoryAccountCleared($0)) }
        values.jsonCacheStore.clearAll = { self.record(.jsonCacheCleared) }
        values.jsonCacheStore.clearScope = { self.record(.jsonAccountCleared($0)) }
        values.previewCacheStore.clear = { self.record(.previewCacheCleared) }
        values.previewCacheStore.clearAccount = { self.record(.previewAccountCleared($0)) }
        values.thumbnailCache.clearMemory = { self.record(.thumbnailMemoryCleared) }
        values.offlineFileStore.removeAll = { self.record(.offlineFilesCleared) }
        values.offlineFileStore.removeAccount = { self.record(.offlineAccountCleared($0)) }
        values.localThumbnailStore.clearAll = { self.record(.uploadThumbnailsCleared) }
        values.localThumbnailStore.clearScope = { self.record(.uploadThumbnailsAccountCleared($0)) }
        values.sessionScratchStore.purge = { self.record(.scratchPurged($0)) }
        values.clientCertificateClient.removeAll = { self.record(.certificatesKept($0)) }
        values.uploadDefaults.retain = { self.record(.uploadDefaultsRetained($0)) }
        values.shareUploads.cancel = { self.record(.shareUploadsKept($0)) }
        values.cacheScope.set = { scope in self.scopeCalls.withValue { $0.append(.set(scope)) } }
        values.cacheScope.markWiped = { scope in self.scopeCalls.withValue { $0.append(.markWiped(scope)) } }
        values.cacheScope.markEveryAccountWiped = { self.scopeCalls.withValue { $0.append(.markEveryAccountWiped) } }
        values.authClient.clearActiveSession = {
            self.record(.activeSessionCleared)
            return nil
        }
        values.authClient.removeAccount = {
            self.record(.accountRemoved($0))
            return nil
        }
    }

    /// Lists the accounts the app marks as pending, in the order it does, without keeping any.
    func installPendingLog(into values: inout DependencyValues) {
        values.pendingAccountWipes = PendingAccountWipes(
            accounts: { [] },
            add: { self.record(.pendingAdded($0)) },
            remove: { self.record(.pendingRemoved($0)) }
        )
    }
}

/// Parent of every AppFeature suite that drives the app reducer. Each suite uses `.isolatedDependencies`,
/// so every test has its own dependencies and its own in memory shared values.
@Suite("AppFeature")
enum AppSuites {}

enum AppFixtures {
    static let serverA = URL(string: TestHost.firstServerURLString) ?? URL(fileURLWithPath: "/")
    static let serverB = URL(string: TestHost.secondServerURLString) ?? URL(fileURLWithPath: "/")
    static let userA = User(id: "1", username: TestUser.alice, email: nil, roles: [])
    static let userB = User(id: "2", username: TestUser.bob, email: nil, roles: [])
    static let accountA = TestAccountID.firstServerAlice
    static let accountB = TestAccountID.secondServerBob
    static let downloadScopeA = "afedf24dbf2fc23413b9282ff0b95bae"
    static let downloadScopeB = "c7934fa255b1a9cb66884b5a6730585e"
    static let originA = ClientCertificateOrigin(host: TestHost.firstServer, port: 443)
    static let originB = ClientCertificateOrigin(host: TestHost.secondServer, port: 443)
    static let summaryA = AccountSummary(id: accountA, username: TestUser.alice, serverURL: serverA, isActive: true)
    static let summaryB = AccountSummary(id: accountB, username: TestUser.bob, serverURL: serverB, isActive: true)

    static func credentials(_ serverURL: URL, _ username: String) -> SessionCredentials {
        SessionCredentials(
            serverBaseURL: serverURL,
            authMode: .local,
            cookieName: TestSession.cookieName,
            cookieValue: "v",
            cookieDomain: serverURL.host ?? "",
            cookiePath: "/",
            isCookieSecure: true,
            expiresAt: nil,
            username: username
        )
    }

    static func optimistic(_ serverURL: URL, username: String) -> AppFeature.Destination.State {
        .authenticated(AuthenticatedFeature.State(
            serverURL: serverURL,
            user: User(id: "", username: username, email: nil)
        ))
    }

    static func confirmed(_ serverURL: URL, _ user: User) -> AppFeature.Destination.State {
        .authenticated(AuthenticatedFeature.State(serverURL: serverURL, user: user))
    }

    static func validated(
        _ serverURL: URL,
        _ user: User,
        replacing previous: User? = nil
    ) -> AppFeature.Destination.State {
        let settings = AuthenticatedFeature.State(
            serverURL: serverURL,
            user: previous ?? User(id: "", username: user.username, email: nil)
        ).mainTab.settings
        var state = AuthenticatedFeature.State(serverURL: serverURL, user: user)
        state.mainTab.settings = settings
        return .authenticated(state)
    }

    static func readOnlyListing() -> BrowseResult {
        BrowseResult(
            items: [],
            access: FileAccess(
                canRead: true,
                canWrite: false,
                canUpload: false,
                canDelete: false,
                canShare: false,
                canDownload: true
            ),
            path: TestFolder.docs
        )
    }
}

extension TestStore where State == AppFeature.State, Action == AppFeature.Action {
    func receiveSettingsUser(_ serverURL: URL, _ user: User) async {
        await receive(\.destination.authenticated.mainTab.userChanged)
        await receiveSettingsUserApplied(serverURL, user)
    }

    func receiveSettingsUserApplied(
        _ serverURL: URL,
        _ user: User,
        announced: AuthenticatedFeature.State? = nil
    ) async {
        await receive(\.destination.authenticated.mainTab.settings.userChanged) {
            guard case var .authenticated(current) = $0.destination else { return }
            current.mainTab.settings.user = user
            $0.destination = .authenticated(current)
        }
        await receive(\.destination.authenticated.mainTab.settings.admin.userChanged) {
            $0.destination = announced.map { .authenticated($0) } ?? AppFixtures.confirmed(serverURL, user)
        }
    }
}
