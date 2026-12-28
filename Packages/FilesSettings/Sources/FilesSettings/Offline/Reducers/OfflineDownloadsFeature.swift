import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import Foundation
import Localization
import NetworkClient
import Synchronization

/// The offline download engine. A session lifetime sibling of the tab features (mounted by
/// `MainTabFeature`), so the long running download effect it starts survives the user leaving the
/// Settings screen where it was kicked off. It walks each pinned root over `GET /api/browse`,
/// downloads every file it finds into the durable offline store (`FilesClient.offlineDownloadFile`),
/// and publishes progress through `@Shared` so Settings can render it live.
@Reducer
public struct OfflineDownloadsFeature {
    @ObservableState
    public struct State: Equatable {
        var serverURL: URL
        /// The account whose offline files this feature drives, captured when it is created so work
        /// that outlives an account switch keeps using the account that started it.
        let scope: String
        @Shared(.inMemory(OfflineDownloadProgress.sharedKey)) public var progress = OfflineDownloadProgress()
        /// Roots this in flight `startDownload` newly added to the manifest (ones not already pinned).
        /// Kept so an explicit cancel can roll them back: a pin is written up front so an app kill can
        /// resume, but a user who cancels never wanted those folders pinned, and leaving them makes the
        /// manage screen list folders as downloaded when nothing was.
        public var pendingPinPaths: Set<String> = []

        public init(serverURL: URL = URL(fileURLWithPath: "/")) {
            @Dependency(\.cacheScope) var cacheScope
            self.serverURL = serverURL
            scope = cacheScope.current()
        }

        func resetProgress() {
            $progress.withLock { $0 = OfflineDownloadProgress() }
        }
    }

    public enum Action: Sendable {
        /// Start (or add to) an offline download for the chosen roots. Folders are walked
        /// recursively; files are downloaded directly.
        case startDownload([FileItem])
        case prepared(fileCount: Int)
        case willDownload(name: String)
        case progressed(filesDone: Int, unitsDone: Double)
        case completed
        /// The pinned roots could not be listed (offline or the server is unreachable): nothing was
        /// downloaded yet and the next sync will pick them up.
        case waitingForNetwork
        case failed(String)
        case insufficientSpace(newPins: Set<String>)
        case cancelButtonTapped
        /// Closes a failed run's pill without rolling anything back.
        case dismissStatusButtonTapped
        /// Unpin one file or folder: drops it from the manifest and frees its copies unless another
        /// pinned folder still covers them.
        case unpinButtonTapped(path: String)
        /// The root is gone from the store: lists that show what is pinned read it again.
        case unpinFinished
        /// Roots were removed elsewhere (the manage lists): a run in flight still holds their files.
        case pinnedRootsRemoved
        case removeAllOfflineButtonTapped
        /// Manual "Update Offline Files": re-walk the pinned roots and download only the new/changed
        /// files. Shows progress and a completion even when nothing needed downloading.
        case resyncButtonTapped
        /// Automatic sync on app open / foreground / reconnect: same as `resyncButtonTapped` but silent:
        /// it only surfaces progress if there is actually something new to download, so a launch with
        /// nothing changed shows nothing. `force` bypasses the foreground throttle (used on reconnect).
        case autoSync(force: Bool)
        /// Uploads finished into these folders: each one a pinned folder keeps gets its new files
        /// downloaded, so a file uploaded into a kept folder is kept too. Only those folders are walked.
        case uploadsLanded(destinations: Set<String>)
        /// A background sync failed; clear any progress it was showing without an error banner.
        case autoSyncFailed
        /// The app moved to another account: stop this account's sync and download and drop its
        /// progress, so it neither keeps running behind the new account nor shows up there.
        case accountDeactivated(scope: String)
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case runChanged(RunChange)
        }

        public enum RunChange: Equatable, Sendable {
            case prepared, completed, waitingForNetwork, failed, unpinned
        }
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.offlineFileStore) var offlineFileStore
    @Dependency(\.date) var date
    @Dependency(\.connectivity) var connectivity
    @Dependency(\.deviceStorage) var deviceStorage

    enum Constants {
        /// Files download one at a time, on purpose. The backend streams a single `/api/download` well
        /// but chokes serving several at once over one connection (streams starve), and a starved
        /// stream would hold its slot for minutes under the generous timeout and stall the whole run.
        /// Serial also makes the "X of Y files" count honest and legible: exactly one file is in flight,
        /// so the number is unambiguous instead of several partial files summing to a confusing bar.
        static let maxConcurrentDownloads = 1
        /// How many folder listings to fetch at once while walking the tree in the preparing phase.
        /// Higher than the download fan out: `browse` calls are small and latency bound, so the walk
        /// finishes far quicker without the bandwidth pressure of concurrent file transfers.
        static let maxConcurrentBrowses = 8
        static let downloadTaskName = "OfflineDownload"
        static let syncTaskName = "OfflineSync"
        /// Minimum gap between automatic foreground syncs, so re-walking every pinned folder doesn't
        /// run on every quick app switch. A reconnect or a manual update bypasses it.
        static let autoSyncMinInterval: TimeInterval = 300
    }

    struct CancelID: Hashable {
        let scope: String
    }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce(reduceOfflineDownloads)
    }
}

/// The outcome of walking pinned roots: the files found plus the folders that could not be listed,
/// split by why (see `FolderOutcome`).
struct OfflineWalkResult: Equatable {
    var files: [FileItem]
    /// Folders that could not be listed for a reason that may pass (offline, timeout, 5xx).
    var failedFolders: [String] = []
    /// Folders the server answered 403 for: kept pinned, reported to the user.
    var forbiddenFolders: [String] = []

    var hasIncompleteWalk: Bool {
        !failedFolders.isEmpty
    }

    var hasForbiddenFolders: Bool {
        !forbiddenFolders.isEmpty
    }
}

/// Serialises the running progress across the concurrent download tasks, in units of files rather
/// than bytes so the bar always agrees with the "X of Y files" label. Each finished file contributes
/// a whole unit; each still running file contributes its latest fractional progress (0...1), so the
/// bar climbs smoothly through one large transfer instead of jumping only when a file finishes.
/// `filesDone` counts only successes (for the label); `unitsDone` counts every finished file including
/// failures (so a failed file still advances the bar rather than stalling it).
///
/// A `Mutex` guarded class rather than an actor so the throttled progress callback (already rate
/// limited in the network delegate) can record synchronously rather than through an `await` hop
/// that would mean spawning a task per callback.
final class DownloadProgressCounter: Sendable {
    private struct State {
        var completedUnits = 0
        var successFiles = 0
        var inflight: [Int: Double] = [:]
        var completedKeys: Set<Int> = []

        var currentUnits: Double {
            Double(completedUnits) + inflight.values.reduce(0, +)
        }
    }

    private let state = Mutex(State())

    var savedFiles: Int {
        state.withLock { $0.successFiles }
    }

    /// Records a file's latest fractional progress (0...1, capped so a server over report can't push
    /// the bar past 100%). Returns `nil` for a late callback on an already completed file.
    func progress(key: Int, fileFraction: Double) -> (filesDone: Int, unitsDone: Double)? {
        state.withLock {
            guard !$0.completedKeys.contains(key) else { return nil }
            $0.inflight[key] = min(max(fileFraction, 0), 1)
            return ($0.successFiles, $0.currentUnits)
        }
    }

    /// Marks a file finished: drops its fractional partial and folds a whole unit into the total.
    func complete(key: Int, success: Bool) -> (filesDone: Int, unitsDone: Double) {
        state.withLock {
            $0.inflight[key] = nil
            $0.completedKeys.insert(key)
            $0.completedUnits += 1
            if success {
                $0.successFiles += 1
            }
            return ($0.successFiles, $0.currentUnits)
        }
    }
}
