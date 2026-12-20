import AppStorageKeys
import CoreModels
import FilesClient
import Foundation
import Keychain

/// Work the app does once at launch, before any screen reads stored data.
public enum LaunchMigrations {
    /// The steps and the hold on keychain reads, replaceable in tests.
    struct Steps: Sendable {
        let begin: @Sendable () -> Void
        let sharedGroup: @Sendable () -> Void
        let legacyMac: @Sendable () -> Void
        var finish: @Sendable () -> Void

        static let live = Steps(
            begin: { KeychainMigrationGate.shared.begin() },
            sharedGroup: { KeychainClient.migrateToSharedGroupIfNeeded() },
            legacyMac: { KeychainClient.migrateLegacyMacItemsIfNeeded() },
            finish: { KeychainMigrationGate.shared.finish() }
        )

        static let skipped = Steps(begin: {}, sharedGroup: {}, legacyMac: {}, finish: {})
    }

    /// Moves keychain items an older release stored where the Share Extension can't see them (and,
    /// on the Mac, in the legacy file keychain), so a signed in user never meets "sign in first"
    /// after updating. It runs off the main thread; keychain reads wait for it, so the first
    /// session read never sees a half moved keychain.
    public static func start() {
        AppStorageKeys.migrateAppearance()
        _ = start(steps: UITestEnvironment.isActive ? .skipped : .live)
        Task.detached(priority: .utility) {
            LegacyCacheCleanup.runIfNeeded()
            LegacyWindowFrameCleanup.run()
            HTTPCookieStorage.shared.removeCookies(since: .distantPast)
            await PendingAccountWipeRecovery.runAtLaunch()
            // What an earlier run's thumbnails left over the cap goes before this run adds more.
            CacheAccountScope.trimPreviewCache()
        }
    }

    @discardableResult
    static func start(steps: Steps) -> Task<Void, Never> {
        steps.begin()
        return Task.detached(priority: .userInitiated) {
            defer { steps.finish() }
            steps.sharedGroup()
            steps.legacyMac()
        }
    }
}
