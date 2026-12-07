import ComposableArchitecture
import CoreModels
import FilesClient
import FolderPickerFeature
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
    public struct State: Equatable, Sendable {
        public var serverURL: URL
        public var jobs: IdentifiedArrayOf<DownloadJob> = []
        public var isSheetPresented = false
        @Shared(.inMemory(DownloadAccountScope.sharedKey)) public var downloadScope = ""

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
        case cancelJobTapped(id: UUID)
        case cancelAllTapped
        /// The signed in account changed: the transfer of the account left stops and what it staged goes.
        case accountLeft
        case retryTapped(id: UUID)
        case retryAllFailedTapped
        case clearFinishedTapped
        case clearCompletedTapped
        case sheetPresented(Bool)
        case barTapped
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            /// One item landed in the Downloads tab.
            case itemSaved
            case queueFinished(FinishSummary)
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
                guard !items.isEmpty else { return .none }
                if !state.isActive {
                    state.jobs.removeAll { $0.status.isTerminal }
                }
                for item in items {
                    state.jobs.append(DownloadJob(id: uuid(), item: item, status: .queued))
                }
                return .send(.startNextIfIdle)

            case let .enqueueSaves(requests):
                guard !requests.isEmpty else { return .none }
                if !state.isActive {
                    state.jobs.removeAll { $0.status.isTerminal }
                }
                for request in requests {
                    var job = DownloadJob(id: uuid(), item: request.item, status: .queued, saveTarget: request.target)
                    job.archiveOf = request.archiveOf
                    state.jobs.append(job)
                }
                return .send(.startNextIfIdle)

            case .startNextIfIdle:
                guard state.currentJob == nil,
                      let next = state.jobs.first(where: { $0.status == .queued })
                else { return .none }
                state.jobs[id: next.id]?.status = .downloading
                state.jobs[id: next.id]?.resetTransfer(startedAt: date.now)
                return download(next, serverURL: state.serverURL, scope: state.downloadScope)

            case let .progress(id, progress):
                guard var job = state.jobs[id: id], job.status == .downloading else { return .none }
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
                    state.jobs[id: id]?.status = .failed(Self.message(for: error))
                }
                if state.jobs.contains(where: { $0.status == .queued }) {
                    return .merge(saved, .send(.startNextIfIdle))
                }
                return .concatenate(saved, .send(.delegate(.queueFinished(state.finishSummary))))

            case let .cancelJobTapped(id):
                discardStaged(state.jobs[id: id].map { [$0] } ?? [])
                let wasPending = state.jobs[id: id].map { !$0.status.isTerminal } ?? false
                state.jobs.remove(id: id)
                if state.jobs.isEmpty {
                    state.isSheetPresented = false
                }
                // Cancelling the last pending job means no download response will announce the
                // drain, so items that already landed still need their confirmation and refresh.
                let finished: Effect<Action> = wasPending && !state.isActive && state.savedCount > 0
                    ? .send(.delegate(.queueFinished(state.finishSummary)))
                    : .none
                return .merge(.cancel(id: CancelID.job(id)), .send(.startNextIfIdle), finished)

            case .cancelAllTapped:
                discardStaged(Array(state.jobs))
                let cancels = state.jobs.map { Effect<Action>.cancel(id: CancelID.job($0.id)) }
                let finished: Effect<Action> = state.isActive && state.savedCount > 0
                    ? .send(.delegate(.queueFinished(state.finishSummary)))
                    : .none
                state.jobs.removeAll()
                state.isSheetPresented = false
                return .merge(cancels + [finished])

            case .accountLeft:
                let deviceSaver = deviceSaver
                return .merge(.cancel(id: CancelID.transfers), .run { _ in deviceSaver.discardAll() })

            case let .retryTapped(id):
                guard state.jobs[id: id]?.status.isFailed == true else { return .none }
                state.jobs[id: id]?.status = .queued
                state.jobs[id: id]?.resetTransfer(startedAt: nil)
                return .send(.startNextIfIdle)

            case .retryAllFailedTapped:
                let failed = state.jobs.filter(\.status.isFailed)
                guard !failed.isEmpty else { return .none }
                for job in failed {
                    state.jobs[id: job.id]?.status = .queued
                    state.jobs[id: job.id]?.resetTransfer(startedAt: nil)
                }
                return .send(.startNextIfIdle)

            case .clearFinishedTapped:
                state.jobs.removeAll { $0.status.isTerminal }
                if state.jobs.isEmpty {
                    state.isSheetPresented = false
                }
                return .none

            case .clearCompletedTapped:
                state.jobs.removeAll { $0.status == .completed }
                if state.jobs.isEmpty {
                    state.isSheetPresented = false
                }
                return .none

            case let .sheetPresented(isPresented):
                state.isSheetPresented = isPresented
                return .none

            case .barTapped:
                state.isSheetPresented = true
                return .none

            case .delegate:
                return .none
            }
        }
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
            summary.photosCount = completed.filter { !$0.deviceDestination.shouldKeepStagedCopy }.count
            summary.exportURLs = completed.compactMap { $0.deviceDestination == .files ? $0.savedURL : nil }
            summary.shareURLs = completed.compactMap { $0.deviceDestination == .share ? $0.savedURL : nil }
        #endif
        return summary
    }
}
