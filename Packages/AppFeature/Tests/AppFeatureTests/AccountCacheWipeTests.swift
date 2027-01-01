@testable import AppFeature
import AuthClient
import ComposableArchitecture
import CoreModels
import Dependencies
@testable import FilesClient
import FilesFeature
import FilesSettings
@testable import FilesSupport
import FilesTransfers
import Foundation
import ShareUploads
import Testing
import TestUtils

@Suite("Account cache wipe")
struct AccountCacheWipeTests {
    private enum Fixture {
        static let server = URL(fileURLWithPath: "/")
        static let fetchedAt = MockDate.date
        static let defaultsSuitePrefix = "account-cache-wipe-"
    }

    private final class Counters: Sendable {
        let thumbnailClears = LockIsolated(0)
        let previewClears = LockIsolated<[String]>([])
        let offlineRemovals = LockIsolated<[String]>([])
        let savedEarlierRemovals = LockIsolated<[String]>([])
        let uploadThumbnailClears = LockIsolated<[String]>([])
        let stagedDiscards = LockIsolated(0)
        let markedWiped = LockIsolated<[String]>([])
    }

    private func caches(
        directory: DirectoryCacheStore,
        lists: JSONCacheStore,
        counters: Counters
    ) -> RebuildableCaches {
        RebuildableCaches(
            directoryCacheStore: directory,
            jsonCacheStore: lists,
            previewCacheStore: PreviewCacheStore(
                size: { _ in 0 }, clear: {},
                clearAccount: { scope in counters.previewClears.withValue { $0.append(scope) } }
            ),
            thumbnailCache: ThumbnailCache(
                data: { _ in Data() }, resolvedURL: { _, _, _ in nil },
                clearMemory: { counters.thumbnailClears.withValue { $0 += 1 } }
            ),
            localThumbnailStore: {
                var store = LocalThumbnailStore.testValue
                store.clearScope = { scope in counters.uploadThumbnailClears.withValue { $0.append(scope) } }
                return store
            }()
        )
    }

    private func makeWipe(
        directory: DirectoryCacheStore = .inMemory(),
        lists: JSONCacheStore = .inMemory(),
        pending: PendingAccountWipes = .inMemory(),
        counters: Counters = Counters()
    ) -> AccountCacheWipe {
        AccountCacheWipe(
            rebuildableCaches: caches(directory: directory, lists: lists, counters: counters),
            offlineFileStore: {
                var store = OfflineFileStore.inMemory()
                store.removeAccount = { scope in counters.offlineRemovals.withValue { $0.append(scope) } }
                return store
            }(),
            localDownloadStore: {
                var store = LegacyDownloadStore.testValue
                store.removeAccount = { account in counters.savedEarlierRemovals.withValue { $0.append(account) } }
                return store
            }(),
            deviceSaver: {
                var saver = DeviceSaver.testValue
                saver.discardAll = { counters.stagedDiscards.withValue { $0 += 1 } }
                return saver
            }(),
            pendingWipes: pending,
            cacheScope: {
                var scope = CacheScopeClient.testValue
                scope.markWiped = { account in counters.markedWiped.withValue { $0.append(account) } }
                return scope
            }()
        )
    }

    @Test("wiping an account clears its disk entries, the thumbnails in memory and lists it as pending")
    func wipeClearsEverythingAndListsThePendingAccount() {
        let directory = DirectoryCacheStore.inMemory()
        directory.bound(to: TestAccountID.alice).write(
            serverURL: Fixture.server,
            path: TestFolder.docs,
            result: AppFixtures.readOnlyListing(),
            etag: nil,
            fetchedAt: Fixture.fetchedAt
        )
        directory.bound(to: TestAccountID.bob).write(
            serverURL: Fixture.server,
            path: TestFolder.docs,
            result: AppFixtures.readOnlyListing(),
            etag: nil,
            fetchedAt: Fixture.fetchedAt
        )
        let pending = PendingAccountWipes.inMemory()
        let counters = Counters()

        makeWipe(directory: directory, pending: pending, counters: counters)(TestAccountID.alice)

        #expect(directory.bound(to: TestAccountID.alice).read(serverURL: Fixture.server, path: TestFolder.docs) == nil)
        #expect(directory.bound(to: TestAccountID.bob).read(serverURL: Fixture.server, path: TestFolder.docs) != nil)
        #expect(counters.thumbnailClears.value == 1)
        #expect(counters.previewClears.value == [TestAccountID.alice])
        #expect(counters.offlineRemovals.value == [TestAccountID.alice])
        #expect(counters.savedEarlierRemovals.value == [TestAccountID.alice])
        #expect(counters.uploadThumbnailClears.value == [TestAccountID.alice])
        #expect(counters.stagedDiscards.value == 1)
        #expect(counters.markedWiped.value == [TestAccountID.alice])
        #expect(pending.accounts() == [TestAccountID.alice])
    }

    @Test("wiping an account clears its saved lists and leaves another account's")
    func wipeClearsListsOfOneAccount() {
        let lists = JSONCacheStore.inMemory()
        for scope in [TestAccountID.alice, TestAccountID.bob] {
            lists.bound(to: scope).write(key: TestFolder.docs, data: Data())
        }

        makeWipe(lists: lists)(TestAccountID.alice)

        #expect(lists.bound(to: TestAccountID.alice).read(key: TestFolder.docs) == nil)
        #expect(lists.bound(to: TestAccountID.bob).read(key: TestFolder.docs)?.data == Data())
    }

    @Test("an account left pending by a killed run is wiped by the next launch's pass")
    func pendingAccountSurvivesARestart() throws {
        let suite = "\(Fixture.defaultsSuitePrefix)\(TestID.name())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let directory = DirectoryCacheStore.inMemory()
        makeWipe(directory: directory, pending: .persisted(in: defaults))(TestAccountID.alice)
        directory.bound(to: TestAccountID.alice).write(
            serverURL: Fixture.server,
            path: TestFolder.docs,
            result: AppFixtures.readOnlyListing(),
            etag: nil,
            fetchedAt: Fixture.fetchedAt
        )

        let relaunched = PendingAccountWipes.persisted(in: defaults)
        #expect(relaunched.accounts() == [TestAccountID.alice])
        makeWipe(directory: directory, pending: relaunched).finishPending(liveAccountIDs: [])

        #expect(directory.bound(to: TestAccountID.alice).read(serverURL: Fixture.server, path: TestFolder.docs) == nil)
        #expect(PendingAccountWipes.persisted(in: defaults).accounts().isEmpty)
    }

    @Test("listing the same account twice keeps one entry")
    func pendingListHasNoDuplicates() throws {
        let suite = "\(Fixture.defaultsSuitePrefix)\(TestID.name())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let pending = PendingAccountWipes.persisted(in: defaults)
        pending.add(TestAccountID.alice)
        pending.add(TestAccountID.alice)
        pending.add(TestAccountID.bob)

        #expect(pending.accounts() == [TestAccountID.alice, TestAccountID.bob])
    }

    @Test("a pending account that has a stored session again is unlisted and never wiped")
    func liveAccountIsUnlistedWithoutAWipe() {
        let directory = DirectoryCacheStore.inMemory()
        directory.bound(to: TestAccountID.alice).write(
            serverURL: Fixture.server,
            path: TestFolder.docs,
            result: AppFixtures.readOnlyListing(),
            etag: nil,
            fetchedAt: Fixture.fetchedAt
        )
        directory.bound(to: TestAccountID.bob).write(
            serverURL: Fixture.server,
            path: TestFolder.docs,
            result: AppFixtures.readOnlyListing(),
            etag: nil,
            fetchedAt: Fixture.fetchedAt
        )
        let pending = PendingAccountWipes.inMemory()
        pending.add(TestAccountID.alice)
        pending.add(TestAccountID.bob)
        let counters = Counters()

        makeWipe(directory: directory, pending: pending, counters: counters)
            .finishPending(liveAccountIDs: [TestAccountID.alice])

        #expect(directory.bound(to: TestAccountID.alice).read(serverURL: Fixture.server, path: TestFolder.docs) != nil)
        #expect(directory.bound(to: TestAccountID.bob).read(serverURL: Fixture.server, path: TestFolder.docs) == nil)
        #expect(counters.offlineRemovals.value == [TestAccountID.bob])
        #expect(counters.savedEarlierRemovals.value == [TestAccountID.bob])
        #expect(pending.accounts().isEmpty)
    }

    @Test("an unreadable keychain leaves the pending list and every cache untouched")
    func unreadableKeychainWipesNothing() async {
        struct KeychainFailure: Error {}
        let directory = DirectoryCacheStore.inMemory()
        directory.bound(to: TestAccountID.alice).write(
            serverURL: Fixture.server,
            path: TestFolder.docs,
            result: AppFixtures.readOnlyListing(),
            etag: nil,
            fetchedAt: Fixture.fetchedAt
        )
        let pending = PendingAccountWipes.inMemory()
        pending.add(TestAccountID.alice)
        var authClient = AuthClient.previewValue
        authClient.listSessionsOrThrow = { throw AuthClientError.keychain(String(describing: KeychainFailure())) }

        await makeWipe(directory: directory, pending: pending).finishPending(authClient: authClient)

        #expect(directory.bound(to: TestAccountID.alice).read(serverURL: Fixture.server, path: TestFolder.docs) != nil)
        #expect(pending.accounts() == [TestAccountID.alice])
    }

    @Test("the launch pass wipes a signed out account's leftovers but never a re added live account")
    func launchRecoverySparesLiveAccounts() async {
        let directory = DirectoryCacheStore.inMemory()
        for account in [TestAccountID.alice, TestAccountID.bob] {
            directory.bound(to: account).write(
                serverURL: Fixture.server,
                path: TestFolder.docs,
                result: AppFixtures.readOnlyListing(),
                etag: nil,
                fetchedAt: Fixture.fetchedAt
            )
        }
        let pending = PendingAccountWipes.inMemory()
        pending.add(TestAccountID.alice)
        pending.add(TestAccountID.bob)

        await withDependencies {
            $0.directoryCacheStore = directory
            $0.pendingAccountWipes = pending
            $0.authClient.listSessionsOrThrow = { [Self.session(TestAccountID.alice)] }
        } operation: {
            await PendingAccountWipeRecovery.runAtLaunch()
        }

        #expect(directory.bound(to: TestAccountID.alice).read(serverURL: Fixture.server, path: TestFolder.docs) != nil)
        #expect(directory.bound(to: TestAccountID.bob).read(serverURL: Fixture.server, path: TestFolder.docs) == nil)
        #expect(pending.accounts().isEmpty)
    }

    @Test(
        "The launch cleanup of the shared Downloads folder stops once it has finished, so a user's own files stay",
        arguments: [
            (true, 1),
            (false, 2),
        ]
    )
    func sharedFilesMoveUntilFinished(isFinished: Bool, runs: Int) async {
        let moves = LockIsolated(0)
        await withDependencies {
            $0.defaultAppStorage = .inMemory
            $0.localDownloadStore = LegacyDownloadStore(
                save: { url, _, _ in url },
                list: { _ in [] },
                delete: { _ in },
                rename: { url, _ in url },
                moveSharedFilesToPrivateStorage: {
                    moves.withValue { $0 += 1 }
                    return isFinished
                }
            )
            $0.authClient.listSessionsOrThrow = { [] }
        } operation: {
            await PendingAccountWipeRecovery.runAtLaunch()
            await PendingAccountWipeRecovery.runAtLaunch()
        }

        #expect(moves.value == runs)
    }

    private static func session(_ accountID: String) -> SessionCredentials {
        let parts = accountID.components(separatedBy: "|")
        return SessionCredentials(
            serverBaseURL: URL(string: parts[0]) ?? Fixture.server,
            authMode: .local,
            cookieName: TestSession.cookieName,
            cookieValue: "v",
            cookieDomain: TestHost.server,
            cookiePath: "/",
            isCookieSecure: true,
            expiresAt: nil,
            username: parts.last
        )
    }
}
