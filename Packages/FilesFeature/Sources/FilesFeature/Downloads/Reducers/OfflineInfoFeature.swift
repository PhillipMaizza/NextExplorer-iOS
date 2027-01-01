import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSettings
import FilesSupport
import Foundation

@Reducer
public struct OfflineInfoFeature {
    @ObservableState
    public struct State: Equatable {
        enum Phase: Equatable {
            case closed
            case loading(FileItem)
            case loaded(FileItem, FileMetadata)
            case failed(FileItem, String)
        }

        let serverURL: URL?
        var phase = Phase.closed
        var usage: StorageUsage?

        var item: FileItem? {
            switch phase {
            case .closed: nil
            case let .loading(item), let .loaded(item, _), let .failed(item, _): item
            }
        }
    }

    public enum Action: Equatable, Sendable {
        case infoButtonTapped(OfflinePinnedRoot)
        case retryButtonTapped
        case dismissed
        case metadataResponse(Result<FileMetadata, FilesClientError>)
        case usageResponse(Result<StorageUsage, FilesClientError>)
    }

    private enum CancelID { case load }

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .infoButtonTapped(root):
                return load(OfflineDownloadsFeature.fileItem(from: root, dateModified: .distantPast), &state)

            case .retryButtonTapped:
                return state.item.map { load($0, &state) } ?? .none

            case .dismissed:
                state.phase = .closed
                return .cancel(id: CancelID.load)

            case let .metadataResponse(result):
                guard let item = state.item else { return .none }
                state.phase = switch result {
                case let .success(metadata): .loaded(item, metadata)
                case let .failure(error): .failed(item, error.userMessage)
                }
                return .none

            case let .usageResponse(result):
                state.usage = (try? result.get()).flatMap { $0.isMeaningful ? $0 : nil }
                return .none
            }
        }
    }

    private func load(_ item: FileItem, _ state: inout State) -> Effect<Action> {
        guard let serverURL = state.serverURL else { return .none }
        state.phase = .loading(item)
        state.usage = nil
        return FileInfoLoad.effect(
            for: item,
            serverURL: serverURL,
            metadata: Action.metadataResponse,
            usage: Action.usageResponse
        )
        .cancellable(id: CancelID.load, cancelInFlight: true)
    }
}
