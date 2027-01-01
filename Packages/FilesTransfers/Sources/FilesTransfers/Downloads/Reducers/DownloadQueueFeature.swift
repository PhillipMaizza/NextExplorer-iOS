import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSettings
import FilesSupport
import Foundation
import Localization
import NetworkClient

/// The app wide download queue behind every "Download" action. Owned by `MainTabFeature` so a
/// transfer keeps running across folder and tab changes, and torn down with the session. Items
/// download one at a time straight into the Downloads tab: a file streams verbatim, a folder as a
/// zip the server builds on the fly, with live progress for the bar and the queue sheet.
@Reducer
public struct DownloadQueueFeature {
    @ObservableState
    public struct State: Equatable, Sendable, TransferJobQueue {
        var serverURL: URL
        public var jobs: IdentifiedArrayOf<DownloadJob> = []
        var question: TransferQueueQuestion?
        @Shared(.inMemory(DownloadAccountScope.sharedKey)) var downloadScope = ""

        public init(serverURL: URL) {
            self.serverURL = serverURL
        }
    }

    public enum Action: Equatable, Sendable {
        case enqueue([FileItem])
        /// Mac: items to save where the user chose in Finder.
        case enqueueSaves([DownloadSaveRequest])
        case startNextIfIdle
        case progress(id: UUID, TransferProgress)
        case downloadResponse(id: UUID, Result<URL, FilesClientError>)
        case cancelJobButtonTapped(id: UUID)
        case cancelAllQuestionRequested
        case cancelAllQuestionDismissed
        case cancelAllButtonTapped
        /// The signed in account changed: the transfer of the account left stops and what it staged goes.
        case accountLeft
        case retryButtonTapped(id: UUID)
        case retryAllFailedButtonTapped
        case clearFinishedButtonTapped
        case clearCompletedButtonTapped
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case itemSaved
            case queueFinished(FinishSummary)
            case queueEmptied
        }
    }

    enum Constants {
        static let folderArchiveExtension = "zip"
        /// A rate needs a little history before it means anything.
        static let minimumElapsedForRate: TimeInterval = 1
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.localDownloadStore) var localDownloadStore
    @Dependency(\.deviceSaver) var deviceSaver
    @Dependency(\.sessionScratchStore) var sessionScratchStore
    @Dependency(\.offlineFileStore) var offlineFileStore
    @Dependency(\.cacheScope) var cacheScopeSource
    @Dependency(\.uuid) var uuid
    @Dependency(\.date) var date
    enum CancelID: Hashable {
        case job(UUID)
        /// Every transfer of the queue, whichever account started it.
        case transfers
    }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .enqueue(requested):
                #if os(macOS)
                    let items = requested
                #else
                    // Save to Device takes files only: a folder has no single file to hand to Photos or Files.
                    let items = requested.filter { !$0.isDirectory }
                #endif
                return enqueueJobs(&state, items.map { DownloadJob(id: uuid(), item: $0, status: .queued) })

            case let .enqueueSaves(requests):
                return enqueueJobs(&state, requests.map { request in
                    var job = DownloadJob(id: uuid(), item: request.item, status: .queued, saveTarget: request.target)
                    job.archiveOf = request.archiveOf
                    return job
                })

            case .startNextIfIdle:
                guard let next = state.startNextQueued() else { return .none }
                state.jobs[id: next.id]?.resetTransfer(startedAt: date.now)
                return download(next, serverURL: state.serverURL, scope: state.downloadScope)

            case let .progress(id, progress):
                guard var job = state.jobs[id: id], job.status == .running else { return .none }
                job.receivedBytes = progress.receivedBytes
                job.expectedBytes = progress.expectedBytes
                if let startedAt = job.startedAt {
                    let elapsed = date.now.timeIntervalSince(startedAt)
                    if elapsed >= Constants.minimumElapsedForRate {
                        job.bytesPerSecond = Double(progress.receivedBytes) / elapsed
                    }
                }
                state.jobs[id: id] = job
                return .none

            case let .downloadResponse(id, result):
                guard state.jobs[id: id] != nil else { return .none }
                var saved: Effect<Action> = .none
                switch result {
                case let .success(url):
                    state.jobs[id: id]?.status = .completed
                    #if os(macOS)
                        if state.jobs[id: id]?.saveTarget != nil {
                            state.jobs[id: id]?.savedURL = url
                        }
                    #else
                        if state.jobs[id: id]?.deviceDestination.shouldKeepStagedCopy == true {
                            state.jobs[id: id]?.savedURL = url
                        }
                    #endif
                    saved = .send(.delegate(.itemSaved))
                case let .failure(error):
                    state.jobs[id: id]?.status = if let remedy = error.transferRemedy {
                        .blocked(Self.message(for: error), remedy)
                    } else {
                        .failed(Self.message(for: error))
                    }
                }
                if state.jobs.contains(where: { $0.status == .queued }) {
                    return .merge(saved, .send(.startNextIfIdle))
                }
                return .concatenate(saved, finish(&state))

            case let .cancelJobButtonTapped(id):
                let discard = discardStaged(state.jobs[id: id].map { [$0] } ?? [])
                let drained = state.removeJob(id: id)
                // Cancelling the last pending job means no download response will announce the
                // drain, so items that already landed still need their confirmation and refresh.
                let finished = drained ? finish(&state) : .none
                return .merge(.cancel(id: CancelID.job(id)), discard, .send(.startNextIfIdle), finished, emptied(state))

            case .cancelAllQuestionRequested:
                state.question = .cancelAll
                return .none

            case .cancelAllQuestionDismissed:
                state.question = nil
                return .none

            case .cancelAllButtonTapped:
                state.question = nil
                let finished = state.hasLandedWhileActive ? finish(&state) : .none
                let discard = discardStaged(Array(state.jobs))
                let cancels = state.jobs.map { Effect<Action>.cancel(id: CancelID.job($0.id)) }
                state.jobs.removeAll()
                return .merge(cancels + [discard, finished, emptied(state)])

            case .accountLeft:
                let deviceSaver = deviceSaver
                return .merge(.cancel(id: CancelID.transfers), .run { _ in deviceSaver.discardAll() })

            case let .retryButtonTapped(id):
                guard state.requeueFailed(id: id, reset: { $0.resetTransfer(startedAt: nil) }) else { return .none }
                return .send(.startNextIfIdle)

            case .retryAllFailedButtonTapped:
                guard state.requeueFailed(reset: { $0.resetTransfer(startedAt: nil) }) else { return .none }
                return .send(.startNextIfIdle)

            case .clearFinishedButtonTapped:
                state.removeJobs { $0.isTerminal }
                return emptied(state)

            case .clearCompletedButtonTapped:
                state.removeJobs { $0 == .completed }
                return emptied(state)

            case .delegate:
                return .none
            }
        }
    }
}

private extension DownloadQueueFeature {
    func enqueueJobs(_ state: inout State, _ jobs: [DownloadJob]) -> Effect<Action> {
        guard state.enqueue(jobs) else { return .none }
        return .send(.startNextIfIdle)
    }

    func finish(_ state: inout State) -> Effect<Action> {
        let summary = state.finishSummary
        #if os(iOS)
            state.handOverStagedFiles()
        #endif
        return .send(.delegate(.queueFinished(summary)))
    }

    func emptied(_ state: State) -> Effect<Action> {
        state.jobs.isEmpty ? .send(.delegate(.queueEmptied)) : .none
    }
}

private extension DownloadQueueFeature.DownloadJob {
    mutating func resetTransfer(startedAt: Date?) {
        receivedBytes = 0
        expectedBytes = nil
        bytesPerSecond = nil
        self.startedAt = startedAt
    }
}

private extension DownloadQueueFeature.State {
    #if os(iOS)
        mutating func handOverStagedFiles() {
            for id in jobs.ids where jobs[id: id]?.status == .completed {
                jobs[id: id]?.savedURL = nil
            }
        }
    #endif

    var finishSummary: DownloadQueueFeature.FinishSummary {
        let completed = jobs.filter { $0.status == .completed }
        var summary = DownloadQueueFeature.FinishSummary(
            savedCount: completed.count,
            failedCount: jobs.filter(\.status.isFailed).count,
            lastSavedURL: nil
        )
        #if os(macOS)
            summary.lastSavedURL = lastSavedURL
        #else
            summary.photosCount = completed.count { !$0.deviceDestination.shouldKeepStagedCopy }
            summary.exportURLs = completed.compactMap { $0.deviceDestination == .files ? $0.savedURL : nil }
            summary.shareURLs = completed.compactMap { $0.deviceDestination == .share ? $0.savedURL : nil }
        #endif
        return summary
    }
}
