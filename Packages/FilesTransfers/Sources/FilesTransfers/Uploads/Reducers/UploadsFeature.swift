import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSettings
import FilesSupport
import Foundation
import Localization
import ShareUploads

/// The app wide upload queue. Owned by `MainTabFeature` so its state and effects outlive any
/// folder screen or tab switch. Files upload one at a time (sequential, matching
/// `BrowseFeature.startBulkDownload`); each job targets the folder it was started from. When
/// the queue drains, the parent is told which folders changed so it can refetch just those.
@Reducer
public struct UploadsFeature {
    @ObservableState
    public struct State: Equatable, Sendable, TransferJobQueue {
        var serverURL: URL
        public var jobs: IdentifiedArrayOf<UploadJob> = []
        var question: TransferQueueQuestion?

        public init(serverURL: URL) {
            self.serverURL = serverURL
        }
    }

    public enum Action: Equatable, Sendable {
        case enqueue([PendingUpload])
        /// The app returned to the foreground. Jobs that already surfaced as `.failed` (the
        /// connection dropped while suspended) are requeued. A `.running` job without progress for a
        /// while gets a grace first (a suspended app reports none either) and is requeued only when it
        /// still stands still, which means it wedged on a half open connection. Any other is left alone: restarting a
        /// healthy transfer from zero risks duplicating the file on
        /// the server, which the backend has no idempotency key to prevent. Also sweeps stale
        /// staging temp files.
        case appResumed
        case stillnessGraceEnded(id: UUID, lastProgressAt: Date?)
        case startNextIfIdle
        case progress(id: UUID, Double)
        case uploadResponse(id: UUID, Result<Bool, FilesClientError>)
        case cancelJobButtonTapped(id: UUID)
        case cancelAllQuestionRequested
        case cancelAllQuestionDismissed
        case cancelAllButtonTapped
        case retryButtonTapped(id: UUID)
        case retryAllFailedButtonTapped
        case clearFinishedButtonTapped
        case clearCompletedButtonTapped
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case queueFinished(FinishSummary)
            case queueEmptied
        }
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.uploadDefaults) var uploadDefaults
    @Dependency(\.uploadStaging) var uploadStaging
    @Dependency(\.date) var date
    @Dependency(\.continuousClock) var clock
    private enum CancelID: Hashable { case job(UUID), stillnessGrace(UUID) }

    private enum Constants {
        /// A `.running` job without progress for this long may be wedged on a half open connection.
        static let stillAge: TimeInterval = 300
        static let stillnessGrace: Duration = .seconds(30)
        static let maxAutoRetries = 3
        static let minimumElapsedForRate: TimeInterval = 1
    }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .enqueue(requested):
                // A file already in the queue is not added twice: the app asks for the Share Extension's
                // kept files each time it comes forward.
                let pending = requested.filter { state.jobs[id: $0.id] == nil }
                let failed = state.jobs.filter(\.status.isFailed)
                guard state.enqueue(pending.map { UploadJob(upload: $0, progress: 0, status: .queued) })
                else { return .none }
                let scratch = FileManager.default.temporaryDirectory.path
                let dropped = failed
                    .filter { state.jobs[id: $0.id] == nil && $0.upload.fileURL.path.hasPrefix(scratch) }
                return .merge(discard(dropped.map(\.upload.fileURL)), .send(.startNextIfIdle))

            case .appResumed:
                // Sweep any temp files a cancelled or crashed staging run left behind.
                let sweep: Effect<Action> = .run { [uploadStaging] _ in await uploadStaging.sweepStale() }
                let cutoff = date.now.addingTimeInterval(-Constants.stillAge)
                let clock = clock
                let graces = state.jobs
                    .filter { $0.status == .running && ($0.lastProgressAt ?? date.now) < cutoff }
                    .map { job in
                        Effect<Action>.run { send in
                            try await clock.sleep(for: Constants.stillnessGrace)
                            await send(.stillnessGraceEnded(id: job.id, lastProgressAt: job.lastProgressAt))
                        }
                        .cancellable(id: CancelID.stillnessGrace(job.id), cancelInFlight: true)
                    }
                return .merge([sweep, requeue(state.jobs.filter(\.status.isInterrupted), &state)] + graces)

            case let .stillnessGraceEnded(id, lastProgressAt):
                guard let job = state.jobs[id: id], job.status == .running, job.lastProgressAt == lastProgressAt
                else { return .none }
                return requeue([job], &state)

            case .startNextIfIdle:
                guard let next = state.startNextQueued() else { return .none }
                guard uploadDefaults.loadActive().allows(bytes: next.upload.size ?? 0) else {
                    state.jobs[id: next.id]?.status = .failed(L10n.Uploads.overLimit)
                    return startNextOrFinish(state)
                }
                state.jobs[id: next.id]?.progress = 0
                state.jobs[id: next.id]?.startedAt = date.now
                state.jobs[id: next.id]?.lastProgressAt = date.now
                state.jobs[id: next.id]?.fractionPerSecond = nil
                return upload(next, serverURL: state.serverURL)

            case let .progress(id, value):
                guard var job = state.jobs[id: id], job.status == .running else { return .none }
                job.progress = value
                job.lastProgressAt = date.now
                if let startedAt = job.startedAt {
                    let elapsed = date.now.timeIntervalSince(startedAt)
                    if elapsed >= Constants.minimumElapsedForRate {
                        job.fractionPerSecond = value / elapsed
                    }
                }
                state.jobs[id: id] = job
                return .none

            case let .uploadResponse(id, result):
                guard let job = state.jobs[id: id] else { return .none }
                switch result {
                case .success:
                    state.jobs[id: id]?.status = .completed
                    state.jobs[id: id]?.progress = 1
                    FileUndoEntry.forgetCreation(of: job.upload.destination)
                case let .failure(error):
                    let message = Self.message(for: error)
                    state.jobs[id: id]?.status = if Self.isTransportFailure(error) {
                        .interrupted(message)
                    } else if error.isPayloadTooLarge {
                        .rejected(message)
                    } else if let remedy = error.transferRemedy {
                        .blocked(message, remedy)
                    } else {
                        .failed(message)
                    }
                }

                return startNextOrFinish(state)

            case let .cancelJobButtonTapped(id):
                let stagedURL = state.jobs[id: id]?.upload.fileURL
                let drained = state.removeJob(id: id)
                // Cancelling the last pending job means no upload response will announce the
                // drain, so files that already landed still need their folder refresh and toast.
                let finished: Effect<Action> = drained
                    ? .send(.delegate(.queueFinished(state.finishSummary)))
                    : .none
                return .merge(
                    .cancel(id: CancelID.job(id)),
                    discard(stagedURL.map { [$0] } ?? []),
                    .send(.startNextIfIdle),
                    finished,
                    emptied(state)
                )

            case .cancelAllQuestionRequested:
                state.question = .cancelAll
                return .none

            case .cancelAllQuestionDismissed:
                state.question = nil
                return .none

            case .cancelAllButtonTapped:
                state.question = nil
                let stagedURLs = state.jobs.map(\.upload.fileURL)
                let cancels = state.jobs.map { Effect<Action>.cancel(id: CancelID.job($0.id)) }
                let finished: Effect<Action> = state.hasLandedWhileActive
                    ? .send(.delegate(.queueFinished(state.finishSummary)))
                    : .none
                state.jobs.removeAll()
                return .merge(cancels + [discard(stagedURLs), finished, emptied(state)])

            case let .retryButtonTapped(id):
                guard state.requeueFailed(id: id, reset: Self.resetRetry) else { return .none }
                return .send(.startNextIfIdle)

            case .retryAllFailedButtonTapped:
                guard state.requeueFailed(reset: Self.resetRetry) else { return .none }
                return .send(.startNextIfIdle)

            case .clearFinishedButtonTapped:
                return clear(&state) { $0.isTerminal }

            case .clearCompletedButtonTapped:
                return clear(&state) { $0 == .completed }

            case .delegate:
                return .none
            }
        }
        .onChange(of: \.unfinishedCount) { _, count in
            Reduce { _, _ in
                @Shared(.unfinishedUploads) var unfinished
                $unfinished.withLock { $0 = count }
                return .none
            }
        }
    }

    private func requeue(_ stalled: IdentifiedArrayOf<UploadJob>, _ state: inout State) -> Effect<Action> {
        guard !stalled.isEmpty else { return .none }
        var effects: [Effect<Action>] = []
        var hasRequeued = false
        var hasNewlyFailed = false
        for job in stalled {
            effects.append(.cancel(id: CancelID.job(job.id)))
            let isFullySent = job.status == .running && job.progress >= 1
            guard !isFullySent, job.autoRetryCount < Constants.maxAutoRetries,
                  uploadStaging.sourceExists(job.upload.fileURL)
            else {
                // A failed job keeps the error it really failed with; only a wedged upload, which
                // never produced one, gets the generic message.
                if case let .interrupted(message) = job.status {
                    state.jobs[id: job.id]?.status = .failed(message)
                } else {
                    state.jobs[id: job.id]?.status = .failed(L10n.Uploads.failedGeneric)
                    hasNewlyFailed = true
                }
                continue
            }
            state.jobs[id: job.id]?.status = .queued
            state.jobs[id: job.id]?.progress = 0
            state.jobs[id: job.id]?.autoRetryCount += 1
            hasRequeued = true
        }
        effects.append(hasRequeued ? .send(.startNextIfIdle) : .none)
        // A wedged upload that is given up on has no response to announce the drained queue.
        if hasNewlyFailed, !state.isActive {
            effects.append(.send(.delegate(.queueFinished(state.finishSummary))))
        }
        return .merge(effects)
    }

    /// Best effort delete of staged temp files once their jobs finish or are removed. Binds the
    /// dependency locally so the `@Sendable` effect closure doesn't capture `self`.
    private func clear(_ state: inout State, where shouldClear: (TransferJobStatus) -> Bool) -> Effect<Action> {
        let stagedURLs = state.removeJobs(where: shouldClear).map(\.upload.fileURL)
        return .merge(discard(stagedURLs), emptied(state))
    }

    private static func resetRetry(_ job: inout UploadJob) {
        job.progress = 0
        job.autoRetryCount = 0
    }

    private func startNextOrFinish(_ state: State) -> Effect<Action> {
        state.jobs.contains { $0.status == .queued }
            ? .send(.startNextIfIdle)
            : .send(.delegate(.queueFinished(state.finishSummary)))
    }

    private func emptied(_ state: State) -> Effect<Action> {
        state.jobs.isEmpty ? .send(.delegate(.queueEmptied)) : .none
    }

    private func discard(_ urls: [URL]) -> Effect<Action> {
        guard !urls.isEmpty else { return .none }
        let uploadStaging = uploadStaging
        return .run { _ in await uploadStaging.discard(urls) }
    }

    static let activityName = "NextExplorer upload"

    private func upload(_ job: UploadJob, serverURL: URL) -> Effect<Action> {
        let filesClient = filesClient
        let uploadStaging = uploadStaging
        let date = date
        return .run { send in await BackgroundActivity.whileTransferring(name: Self.activityName) {
            // Throttle the callbacks (URLSession fires many) so each one does not force a full
            // state diff or view update.
            let lastReported = LockIsolated(ReportedProgress(at: date.now))
            let result: Result<Bool, FilesClientError>
            do {
                result = try await withProgressActions(
                    send: send,
                    bufferingPolicy: .unbounded,
                    action: { .progress(id: job.id, $0) }
                ) { report in
                    try await apiResult {
                        try await filesClient
                            .uploadFile(
                                serverURL,
                                job.upload.fileURL,
                                job.upload.fileName,
                                job.upload.destination
                            ) { fraction in
                                if lastReported.withValue({ $0.advance(to: fraction, at: date.now) }) {
                                    report(fraction)
                                }
                            }
                        return true
                    }
                }
            } catch {
                // Cancelled (`apiResult` rethrows cancellation): send no response.
                return
            }
            if case .success = result {
                await uploadStaging.discard([job.upload.fileURL])
            }
            await send(.uploadResponse(id: job.id, result))
        } }
        .cancellable(id: CancelID.job(job.id))
    }

    private static func isTransportFailure(_ error: FilesClientError) -> Bool {
        switch error {
        case .offline, .network: true
        default: false
        }
    }

    private static func message(for error: FilesClientError) -> String {
        switch error {
        case let .serverMessage(_, message): message
        case .sessionExpired, .rateLimited, .forbidden, .network, .offline, .timedOut, .clientCertificateRequired,
             .clientCertificateRejected, .serverCertificateNotTrusted, .serverCertificateChanged: error.userMessage
        case .changedOnServer, .decoding, .server, .archivePasswordRequired, .archiveInvalidPassword:
            L10n.Uploads.failedGeneric
        }
    }
}

public extension SharedKey where Self == AppStorageKey<Int>.Default {
    static var unfinishedUploads: Self {
        Self[.appStorage("unfinishedUploads"), default: 0]
    }

    static var lostShareUploads: Self {
        Self[.appStorage("lostShareUploads"), default: 0]
    }
}

private extension UploadsFeature.State {
    var unfinishedCount: Int {
        let scratch = FileManager.default.temporaryDirectory.path
        return jobs
            .count { (!$0.status.isTerminal || $0.status.isInterrupted) && $0.upload.fileURL.path.hasPrefix(scratch) }
    }

    var finishSummary: UploadsFeature.FinishSummary {
        let completed = jobs.filter { $0.status == .completed }
        return UploadsFeature.FinishSummary(
            uploadedCount: completed.count,
            failedCount: jobs.filter(\.status.isFailed).count,
            lastDestination: completed.last?.upload.destination,
            changedPaths: Set(completed.map(\.upload.destination))
        )
    }
}

private struct ReportedProgress {
    private static let step = 0.02
    private static let interval: TimeInterval = 30

    var fraction = 0.0
    var at: Date

    mutating func advance(to newFraction: Double, at now: Date) -> Bool {
        let isStep = newFraction >= 1 || newFraction - fraction >= Self.step
        guard isStep || now.timeIntervalSince(at) >= Self.interval else { return false }
        fraction = newFraction
        at = now
        return true
    }
}
