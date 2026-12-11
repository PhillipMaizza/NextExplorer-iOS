import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Localization

@Reducer
public struct SavedFileActionsFeature {
    public struct State: Equatable {
        var deleteConfirmationItem: LocalDownload?
        var renameItem: LocalDownload?
        var previewedDownload: LocalDownload?
        var downloadScope: String
    }

    public enum Action: Equatable, Sendable {
        case downloadPreviewTapped(LocalDownload)
        case deleteTapped(LocalDownload)
        case deleteCancelled
        case deleteConfirmed
        case renameTapped(LocalDownload)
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
        Reduce(reduceSavedFile)
    }

    func reduceSavedFile(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .downloadPreviewTapped(download):
            state.previewedDownload = download
            return .none

        case let .deleteTapped(download):
            state.previewedDownload = nil
            state.deleteConfirmationItem = download
            return .none

        case .deleteCancelled:
            state.deleteConfirmationItem = nil
            return .none

        case .deleteConfirmed:
            return confirmDelete(&state)

        case let .renameTapped(download):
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

extension OfflineTabFeature.State {
    var savedFileContext: SavedFileActionsFeature.State {
        get {
            SavedFileActionsFeature.State(
                deleteConfirmationItem: deleteConfirmationItem,
                renameItem: renameItem,
                previewedDownload: previewedDownload,
                downloadScope: downloadScope
            )
        }
        set {
            deleteConfirmationItem = newValue.deleteConfirmationItem
            renameItem = newValue.renameItem
            previewedDownload = newValue.previewedDownload
        }
    }
}
