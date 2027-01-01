import CoreModels
import FilesClient
import Foundation
import NetworkClient
import NXTFoundation
import Synchronization

/// Uploads files shared from other apps in a background URLSession, so they keep going after the
/// share sheet closes and while the device sleeps. Each batch is staged in the App Group container
/// (the system reads the upload bodies from there) with a manifest beside it, so whichever process
/// receives the session's events (the extension while it lives, the app once the system wakes it)
/// can finish the batch: delete what was sent and post one notification for the lot.
///
/// A batch with failures keeps those files' envelopes (and a `finished` marker so it is reported
/// once) until the user retries them or `failedRetention` passes. Dismissing the notification
/// never deletes anything.
///
/// `@unchecked Sendable`: mutable state is behind `lock`; URLSession calls the delegate on its own
/// serial queue.
public final class BackgroundUploader: NSObject, @unchecked Sendable {
    public static let shared = BackgroundUploader()

    /// Every batch session's identifier starts with this, so the app knows which wake ups are its.
    static let identifierPrefix = "\(AppIdentity.bundleIdentifier).uploads."
    /// A day: room for big videos on a slow or interrupted link.
    static let resourceTimeout: TimeInterval = .day
    /// A started batch with no live task and a staged one never started are leftovers after this.
    static let staleAge: TimeInterval = .hour
    /// Another process (the extension) may still own a batch this young, so the app leaves it alone.
    static let youngAge: TimeInterval = 5 * 60
    /// The extension touches the manifest while it starts tasks: one touched this recently is young
    /// whatever its start date says.
    static let heartbeatAge: TimeInterval = 2 * 60
    /// How long the failed files of a finished batch stay on disk for a retry.
    static let failedRetention: TimeInterval = 3 * TimeInterval.day
    /// After reconnecting, how long pending events get to arrive before a batch counts as abandoned.
    static let abandonGrace: TimeInterval = 30
    /// The system gives a wake up about 30 seconds; its completion handler is called before that.
    static let eventsTimeout: TimeInterval = 25
    static let signInFlagPrefix = "shareUploads.needsSignIn."

    enum Constants {
        static let removingPrefix = ".removing-"
    }

    let root: URL
    let notifier: UploadNotifier
    let notifications: NotificationCenterClient
    let defaults: UserDefaults
    let now: @Sendable () -> Date
    let availableCapacity: @Sendable (URL) -> Int64?
    let deferredUploads: DeferredUploads?
    let startTasks: (@Sendable (_ sessionIdentifier: String, _ specs: [UploadTaskSpec]) -> Void)?
    let queryTasks: (@Sendable (
        _ sessionIdentifier: String,
        _ completion: @escaping @Sendable (LiveTasks) -> Void
    ) -> Void)?
    let removeEnvelope: @Sendable (URL) -> Void
    let files: FileOperations
    let certificates: ClientCertificateChallengeHandler
    let trustEvaluator: any ServerTrustEvaluating
    let events: EventsEnvironment
    let lock = NSLock()
    let retryLock = Mutex(())
    var sessions: [String: URLSession] = [:]
    var resubmitted: [String: Set<Int>] = [:]
    var eventsRegistrations: [String: EventsRegistration] = [:]

    init(
        root: URL = BackgroundUploader.defaultRoot,
        notifier: UploadNotifier = .live,
        notifications: NotificationCenterClient = .live,
        certificates: ClientCertificateChallengeHandler = .shared,
        trustEvaluator: any ServerTrustEvaluating = PinnedServerTrustEvaluator(store: .shared),
        defaults: UserDefaults = AppGroup.defaults,
        now: @escaping @Sendable () -> Date = { Date() },
        availableCapacity: @escaping @Sendable (URL) -> Int64? = DiskSpace.availableCapacity,
        deferredUploads: DeferredUploads? = .live,
        events: EventsEnvironment = .live,
        startTasks: (@Sendable (_ sessionIdentifier: String, _ specs: [UploadTaskSpec]) -> Void)? = nil,
        queryTasks: (@Sendable (_ sessionIdentifier: String, _ completion: @escaping @Sendable (LiveTasks) -> Void)
            -> Void)? = nil,
        removeEnvelope: @escaping @Sendable (URL) -> Void = { try? FileManager.default.removeItem(at: $0) },
        files: FileOperations = FileOperations()
    ) {
        self.events = events
        self.root = root
        self.notifier = notifier
        self.notifications = notifications
        self.certificates = certificates
        self.trustEvaluator = trustEvaluator
        self.defaults = defaults
        self.now = now
        self.availableCapacity = availableCapacity
        self.deferredUploads = deferredUploads
        self.startTasks = startTasks
        self.queryTasks = queryTasks
        self.removeEnvelope = removeEnvelope
        self.files = files
    }

    static var defaultRoot: URL {
        (AppGroup.containerURL ?? FileManager.default.temporaryDirectory)
            .appendingPathComponent("SharedUploads", isDirectory: true)
    }

    static func ownsSession(_ identifier: String) -> Bool {
        identifier.hasPrefix(identifierPrefix)
    }

    func directory(of batchID: String) -> URL {
        root.appendingPathComponent(batchID, isDirectory: true)
    }

    /// A new batch for `credentials`' server, uploading into `destination`. Add files with
    /// `stage`, then `start` it.
    public func makeBatch(credentials: SessionCredentials, destination: String) throws -> UploadBatch {
        let id = UUID().uuidString
        let directory = directory(of: id)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var batch = UploadBatch(
            id: id, directory: directory, credentials: credentials, destination: destination,
            availableCapacity: availableCapacity
        )
        batch.deferredUploads = deferredUploads
        batch.deferralBytes = DeferredUploads.directLimitBytes(for: credentials.serverBaseURL, defaults: defaults)
        batch.uploadDefaults = UploadDefaultsClient.live(defaults: defaults).load(credentials.accountID)
        return batch
    }

    /// Hands every staged file to the system. The manifest goes first: a task can finish before
    /// this returns, and finishing needs it.
    func start(_ batch: UploadBatch) throws {
        // A batch of only big files has nothing for the system to send: the app takes them over.
        guard !batch.staged.isEmpty else {
            try batch.deferredFolders.forEach(DeferredUploads.commit)
            batch.directory.removeQuietly()
            postDeferredNotice(for: batch)
            return
        }
        let manifest = Manifest(
            accountID: batch.credentials.accountID,
            destination: batch.destination,
            fileNames: batch.staged.map(\.fileName),
            envelopes: batch.staged.map(\.envelopeURL.lastPathComponent),
            contentTypes: batch.staged.map(\.contentType),
            serverURL: batch.credentials.serverBaseURL,
            startedAt: now()
        )
        try manifest.save(in: batch.directory)
        try batch.deferredFolders.forEach(DeferredUploads.commit)
        submit(
            Array(batch.staged.indices),
            of: manifest,
            in: batch.directory,
            credentials: batch.credentials,
            batchID: batch.id
        )
        postDeferredNotice(for: batch)
    }

    /// Only once the batch is safely started: a failed start discards the kept files again.
    func postDeferredNotice(for batch: UploadBatch) {
        guard batch.deferredCount > 0 else { return }
        UploadNotifier.postDeferred(count: batch.deferredCount, using: notifications)
    }

    func submit(
        _ indices: [Int], of manifest: Manifest, in directory: URL, credentials: SessionCredentials, batchID: String
    ) {
        let specs = Self.taskSpecs(for: indices, of: manifest, in: directory, credentials: credentials)
        let identifier = Self.identifierPrefix + batchID
        Manifest.touch(directory, at: now())
        if let startTasks {
            startTasks(identifier, specs)
            return
        }
        let session = session(for: identifier)
        for spec in specs {
            Manifest.touch(directory, at: now())
            let task = session.uploadTask(with: spec.request, fromFile: spec.envelopeURL)
            task.taskDescription = String(spec.index)
            task.resume()
        }
    }

    static func taskSpecs(
        for indices: [Int], of manifest: Manifest, in directory: URL, credentials: SessionCredentials
    ) -> [UploadTaskSpec] {
        indices.map { index in
            // The cookie only ever goes to its own account's server, never to the manifest's word for it.
            var request = UploadRequest.request(
                serverURL: credentials.serverBaseURL,
                contentType: manifest.contentTypes[index]
            )
            // A background session keeps no cookie jar of its own: the session cookie rides here.
            request.setValue(credentials.cookieHeader, forHTTPHeaderField: HTTPHeaderField.cookie)
            return UploadTaskSpec(
                index: index, request: request, envelopeURL: directory.appendingPathComponent(manifest.envelopes[index])
            )
        }
    }

    /// Drops a batch that was never started (the user cancelled while files were being read).
    public func discard(_ batch: UploadBatch) {
        batch.discardSeeds()
        batch.deferredFolders.forEach(DeferredUploads.remove)
        batch.directory.removeQuietly()
    }

    func session(for identifier: String) -> URLSession {
        lock.withLock {
            if let existing = sessions[identifier] {
                return existing
            }
            let configuration = URLSessionConfiguration.background(withIdentifier: identifier)
            configuration.sharedContainerIdentifier = AppGroup.identifier
            configuration.sessionSendsLaunchEvents = true
            configuration.isDiscretionary = false
            configuration.httpShouldSetCookies = false
            configuration.httpCookieStorage = nil
            configuration.urlCache = nil
            // A handshake the server refuses is retried, not failed: cap the whole upload so a
            // batch that can't go through still ends, says so and cleans up.
            configuration.timeoutIntervalForResource = Self.resourceTimeout
            let session = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
            sessions[identifier] = session
            return session
        }
    }

    func batchID(of session: URLSession) -> String? {
        guard let identifier = session.configuration.identifier, Self.ownsSession(identifier) else { return nil }
        return String(identifier.dropFirst(Self.identifierPrefix.count))
    }
}

extension BackgroundUploader: URLSessionTaskDelegate {
    public func urlSession(
        _: URLSession, didReceive challenge: URLAuthenticationChallenge
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        if let answer = certificates.handle(challenge) {
            return answer
        }
        return await trustEvaluator.evaluate(challenge)
    }

    public func urlSession(
        _ session: URLSession, task _: URLSessionTask, didReceive challenge: URLAuthenticationChallenge
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        await urlSession(session, didReceive: challenge)
    }

    /// The upload endpoint never redirects. Following one would resend the session cookie (a header
    /// set by hand survives redirects) and the file to wherever it points, so the upload fails instead.
    public func urlSession(
        _: URLSession, task _: URLSessionTask, willPerformHTTPRedirection _: HTTPURLResponse,
        newRequest _: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }

    public func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        guard let batchID = batchID(of: session), let index = task.taskDescription.flatMap(Int.init) else { return }
        let result = Self.result(response: task.response as? HTTPURLResponse, error: error)
        complete(batchID: batchID, index: index, result: result)
    }

    public func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        guard let identifier = session.configuration.identifier else { return }
        completeEvents(identifier: identifier)
    }

    /// The last upload invalidates the session, which can land before "finished events": the
    /// system's completion handler must still be called, exactly once.
    public func urlSession(_ session: URLSession, didBecomeInvalidWithError _: (any Error)?) {
        guard let identifier = session.configuration.identifier else { return }
        completeEvents(identifier: identifier)
    }
}

/// What a background session is still running: how many tasks, and which files of the batch they carry.
struct LiveTasks: Equatable, Sendable {
    var count: Int
    let indexes: Set<Int>
}

struct UploadTaskSpec: Equatable, Sendable {
    let index: Int
    var request: URLRequest
    let envelopeURL: URL
}
