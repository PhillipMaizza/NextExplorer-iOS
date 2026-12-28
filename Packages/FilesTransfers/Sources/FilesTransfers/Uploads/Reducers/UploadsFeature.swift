import ComposableArchitecture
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
        /// connection dropped while suspended) are requeued, as is any job still `.running`
        /// well past a plausible transfer time, which means it wedged on a half open
        /// connection. A job that is `.running` and recent is left alone to finish or fail
        /// on its own: restarting a healthy transfer from zero risks duplicating the file on
        /// the server, which the backend has no idempotency key to prevent. Also sweeps stale
        /// staging temp files.
        case appResumed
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
    private enum CancelID: Hashable { case job(UUID) }

    private enum Constants {
        /// A job still `.running` after this long across a background/resume is treated as
        /// wedged (a half open connection that never surfaced an error) and restarted. Well
        /// past any realistic single file transfer that a foreground `URLSession` would keep.
        static let wedgedUploadAge: TimeInterval = 300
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
                // A failed job (connection dropped while suspended) is requeued; so is a job
                // still "uploading" long past any real transfer, which means it wedged.
                let cutoff = date.now.addingTimeInterval(-Constants.wedgedUploadAge)
                let stalled = state.jobs.filter { job in
                    job.status.isInterrupted
                        || (job.status == .running && (job.startedAt ?? date.now) < cutoff)
                }
                guard !stalled.isEmpty else { return sweep }
                var effects: [Effect<Action>] = [sweep]
                var hasRequeued = false
                var hasNewlyFailed = false
                for job in stalled {
                    effects.append(.cancel(id: CancelID.job(job.id)))
                    guard job.autoRetryCount < Constants.maxAutoRetries,
                          uploadStaging.sourceExists(job.upload.fileURL)
                    else {
                        // A failed job keeps the error it really failed with; only a wedged upload, which
                        // never produced one, gets the generic message.
                        switch job.status {
                        case let .interrupted(message):
                            state.jobs[id: job.id]?.status = .failed(message)
                        case .failed, .blocked, .rejected:
                            break
                        case .queued, .running, .completed:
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

            case .startNextIfIdle:
                guard let next = state.startNextQueued() else { return .none }
                guard uploadDefaults.loadActive().allows(bytes: next.upload.size ?? 0) else {
                    state.jobs[id: next.id]?.status = .failed(L10n.Uploads.overLimit)
                    return startNextOrFinish(state)
                }
                state.jobs[id: next.id]?.progress = 0
                state.jobs[id: next.id]?.startedAt = date.now
                state.jobs[id: next.id]?.fractionPerSecond = nil
                return upload(next, serverURL: state.serverURL)

            case let .progress(id, value):
                guard var job = state.jobs[id: id], job.status == .running else { return .none }
                job.progress = value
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
                var discardEffect: Effect<Action> = .none
                switch result {
                case .success:
                    state.jobs[id: id]?.status = .completed
                    state.jobs[id: id]?.progress = 1
                    discardEffect = discard([job.upload.fileURL])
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

                return .merge(discardEffect, startNextOrFinish(state))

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
        return .run { send in await BackgroundActivity.whileTransferring(name: Self.activityName) {
            // Throttle the callbacks (URLSession fires many) so each one does not force a full
            // state diff or view update.
            let lastReported = LockIsolated(0.0)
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
                                let shouldForward = lastReported.withValue { last -> Bool in
                                    guard fraction >= 1 || fraction - last >= 0.02 else { return false }
                                    last = fraction
                                    return true
                                }
                                if shouldForward {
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

private extension UploadsFeature.State {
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
