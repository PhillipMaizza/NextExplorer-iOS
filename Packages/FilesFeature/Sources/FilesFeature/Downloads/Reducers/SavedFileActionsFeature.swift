import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSettings
import Foundation
import Localization
import NXTFoundation

@Reducer
public struct SavedFileActionsFeature {
    @ObservableState
    public struct State: Equatable {
        var deleteConfirmationItem: LocalDownload?
        var renameItem: LocalDownload?
        var previewedDownload: LocalDownload?
        @Shared(.inMemory(DownloadAccountScope.sharedKey)) var downloadScope = ""
    }

    public enum Action: BindableAction, Equatable, Sendable {
        case binding(BindingAction<State>)
        case downloadPreviewButtonTapped(LocalDownload)
        case previewDismissed
        case deleteButtonTapped(LocalDownload)
        case deleteCancelled
        case deleteConfirmed
        case renameButtonTapped(LocalDownload)
        case renameCancelled
        case renameConfirmed(String)
        case renameResponse(Result<[LocalDownload], FilesClientError>)
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case removed(LocalDownload.ID)
            case renamed([LocalDownload])
            case failed(String)
        }
    }

    @Dependency(\.localDownloadStore) var localDownloadStore

    public init() {}

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce(reduceSavedFile)
    }

    func reduceSavedFile(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .downloadPreviewButtonTapped(download):
            state.previewedDownload = download
            return .none

        case .previewDismissed:
            state.previewedDownload = nil
            return .none

        case .binding:
            return .none

        case let .deleteButtonTapped(download):
            state.previewedDownload = nil
            state.deleteConfirmationItem = download
            return .none

        case .deleteCancelled:
            state.deleteConfirmationItem = nil
            return .none

        case .deleteConfirmed:
            return confirmDelete(&state)

        case let .renameButtonTapped(download):
            state.previewedDownload = nil
            state.renameItem = download
            return .none

        case .renameCancelled:
            state.renameItem = nil
            return .none

        case let .renameConfirmed(newName):
            return confirmRename(&state, newName: newName)

        case let .renameResponse(.success(downloads)):
            state.renameItem = nil
            return .send(.delegate(.renamed(downloads)))

        case let .renameResponse(.failure(error)):
            state.renameItem = nil
            return .send(.delegate(.failed(error.userMessage)))

        case .delegate:
            return .none
        }
    }

    func confirmDelete(_ state: inout State) -> Effect<Action> {
        guard let download = state.deleteConfirmationItem else { return .none }
        state.deleteConfirmationItem = nil
        let localDownloadStore = localDownloadStore
        return .run { send in
            do {
                try localDownloadStore.delete(download.url)
                await send(.delegate(.removed(download.id)), animation: DSMotion.listDiff)
            } catch {
                guard !Task.isCancelled else { return }
                await send(.delegate(.failed(Self.localStoreError(error).userMessage)))
            }
        }
    }

    func confirmRename(_ state: inout State, newName: String) -> Effect<Action> {
        guard let download = state.renameItem else { return .none }
        let trimmed = newName.trimmed
        guard !trimmed.isEmpty, trimmed != download.fileName else {
            state.renameItem = nil
            return .none
        }
        let localDownloadStore = localDownloadStore
        let downloadScope = state.downloadScope
        return .run { send in
            do {
                _ = try localDownloadStore.rename(download.url, trimmed)
                let list = try localDownloadStore.list(downloadScope)
                await send(.renameResponse(.success(list)))
            } catch {
                guard !Task.isCancelled else { return }
                await send(.renameResponse(.failure(Self.localStoreError(error))))
            }
        }
    }

    static func localStoreError(_ error: Error) -> FilesClientError {
        if let filesError = error as? FilesClientError {
            return filesError
        }
        let message: String = switch (error as? CocoaError)?.code {
        case .fileWriteFileExists:
            L10n.Downloads.errorNameExists
        case .fileWriteInvalidFileName:
            L10n.Downloads.errorInvalidName
        case .fileNoSuchFile, .fileReadNoSuchFile:
            L10n.Downloads.errorMissing
        default:
            L10n.Downloads.errorGeneric
        }
        return .serverMessage(statusCode: 0, message: message)
    }
}
