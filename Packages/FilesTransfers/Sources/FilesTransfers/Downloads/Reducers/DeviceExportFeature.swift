import ComposableArchitecture
import FilesSupport
import Foundation
import Localization

@Reducer
public struct DeviceExportFeature {
    @ObservableState
    public struct State: Equatable {
        public var pendingExportURLs: [URL] = []
        public var pendingShare: KeptFilesShare?
    }

    public enum Action: Sendable {
        case queueFinished(DownloadQueueFeature.FinishSummary)
        case exportFinished(didSave: Bool)
        case shareFinished
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case confirmed(String)
        }
    }

    @Dependency(\.deviceSaver) var deviceSaver

    init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .queueFinished(summary):
                if !summary.shareURLs.isEmpty {
                    state.pendingShare = KeptFilesShare(urls: (state.pendingShare?.urls ?? []) + summary.shareURLs)
                }
                if !summary.exportURLs.isEmpty {
                    state.pendingExportURLs += summary.exportURLs
                } else if summary.shareURLs.isEmpty, summary.failedCount == 0, summary.photosCount > 0 {
                    return .send(.delegate(.confirmed(L10n.DownloadQueue.savedToPhotos)))
                }
                return .none

            case let .exportFinished(didSave):
                let staged = state.pendingExportURLs
                state.pendingExportURLs = []
                let confirm: Effect<Action> = didSave
                    ? .send(.delegate(.confirmed(L10n.DownloadQueue.savedToDevice)))
                    : .none
                return .merge(discard(staged), confirm)

            case .shareFinished:
                let shared = state.pendingShare?.urls ?? []
                state.pendingShare = nil
                return discard(shared)

            case .delegate:
                return .none
            }
        }
    }

    private func discard(_ urls: [URL]) -> Effect<Action> {
        let deviceSaver = deviceSaver
        return .run { _ in deviceSaver.discard(urls) }
    }
}
