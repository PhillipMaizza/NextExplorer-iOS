import AuthClient
import ComposableArchitecture
import CoreModels
import FilesClient
import FilesFeature
import FilesSettings
import FilesSupport
import FilesTransfers
import ShareUploads

/// Removes one account's data from every cache while other accounts stay signed in (rule #11): the
/// disk stores, the preview and offline files, and the in memory thumbnails.
/// A full teardown still uses each store's `clearAll`.
///
/// Effects of the account's screens may still be writing when the wipe starts, so it runs twice:
/// `markPending` lists the account before its session is dropped, `wipe` clears it, and
/// `finishPending` runs again once the account's screens are gone (their effects cancelled) and
/// unlists it. Anything left listed by a kill is wiped by `finishPending` at the next launch. An
/// account that has a stored session again (signed back in) is unlisted without being wiped.
struct AccountCacheWipe: Sendable {
    let rebuildableCaches: RebuildableCaches
    let offlineFileStore: OfflineFileStore
    let localDownloadStore: LegacyDownloadStore
    let deviceSaver: DeviceSaver
    let pendingWipes: PendingAccountWipes
    let cacheScope: CacheScopeClient

    /// Built from the current dependencies, for every place that wipes an account.
    static var fromDependencies: AccountCacheWipe {
        @Dependency(\.offlineFileStore) var offlineFileStore
        @Dependency(\.localDownloadStore) var localDownloadStore
        @Dependency(\.deviceSaver) var deviceSaver
        @Dependency(\.pendingAccountWipes) var pendingAccountWipes
        @Dependency(\.cacheScope) var cacheScope
        return AccountCacheWipe(
            rebuildableCaches: .fromDependencies,
            offlineFileStore: offlineFileStore,
            localDownloadStore: localDownloadStore,
            deviceSaver: deviceSaver,
            pendingWipes: pendingAccountWipes,
            cacheScope: cacheScope
        )
    }

    func callAsFunction(_ accountID: String) {
        markPending(accountID)
        wipe(accountID)
    }

    func signOut(_ accountID: String, authClient: AuthClient) async throws -> SessionCredentials? {
        markPending(accountID)
        do {
            let next = try await authClient.removeAccount(accountID)
            wipe(accountID)
            return next
        } catch {
            pendingWipes.remove(accountID)
            throw error
        }
    }

    func wipeLocked(_ accountID: String) {
        markPending(accountID)
        wipe(accountID)
        pendingWipes.remove(accountID)
    }

    func markPending(_ accountID: String) {
        pendingWipes.add(accountID)
    }

    func finishPending(liveAccountIDs: Set<String>) {
        for accountID in pendingWipes.accounts() {
            if !liveAccountIDs.contains(accountID) {
                wipe(accountID)
            }
            pendingWipes.remove(accountID)
        }
    }

    /// Does nothing when the stored sessions can't be read, so an unreadable keychain never makes a
    /// live account look signed out.
    func finishPending(authClient: AuthClient) async {
        guard let sessions = try? await authClient.listSessionsOrThrow() else { return }
        finishPending(liveAccountIDs: Set(sessions.map(\.accountID)))
    }

    func wipe(_ accountID: String) {
        // A download still landing for this account is dropped by its `CacheAccountScope.wipeStamp`.
        cacheScope.markWiped(accountID)
        rebuildableCaches.clearAccount(accountID)
        offlineFileStore.removeAccount(accountID)
        localDownloadStore.removeAccount(accountID)
        // Files staged for the Save to Files panel belong to the account that fetched them.
        deviceSaver.discardAll()
    }
}

/// Finishes the account wipes an earlier run started and did not complete (the app was killed
/// before its second pass). Call once at launch.
enum PendingAccountWipeRecovery {
    private enum Constants {
        static let didMoveSharedFilesKey = "sharedDownloadsMoveDidRun"
    }

    static func runAtLaunch() async {
        @Dependency(\.authClient) var authClient
        let wipe = AccountCacheWipe.fromDependencies
        // A kill can leave staged copies behind: nothing is waiting for them at launch.
        wipe.deviceSaver.discardAll()
        // Older versions saved into folders the Files app shows: move them private, by owner.
        @Dependency(\.defaultAppStorage) var defaults
        if !defaults.bool(forKey: Constants.didMoveSharedFilesKey),
           wipe.localDownloadStore.moveSharedFilesToPrivateStorage()
        {
            defaults.set(true, forKey: Constants.didMoveSharedFilesKey)
        }
        await wipe.finishPending(authClient: authClient)
    }
}
