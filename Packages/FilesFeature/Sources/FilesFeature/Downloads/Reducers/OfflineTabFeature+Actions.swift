import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Foundation
import Localization
import SwiftUI

extension OfflineTabFeature {
    static func displayedPinned(
        _ usages: IdentifiedArrayOf<OfflinePinnedRootUsage>,
        searchQuery: String,
        sortOption: SortOption,
        sortDirection: BrowseFeature.SortDirection
    ) -> [OfflinePinnedRootUsage] {
        let matches = usages.enumerated().filter {
            searchQuery.isEmpty || SearchMatch.matches(query: searchQuery, in: $0.element.displayName)
        }
        let sorted = matches.sorted { lhs, rhs in
            switch sortOption {
            case .name:
                lhs.element.displayName.localizedCaseInsensitiveCompare(rhs.element.displayName) == .orderedAscending
            case .size:
                lhs.element.sizeBytes < rhs.element.sizeBytes
            case .dateAdded:
                lhs.offset < rhs.offset
            }
        }
        return (sortDirection == .ascending ? sorted : sorted.reversed()).map(\.element)
    }

    func load(_ state: inout State) -> Effect<Action> {
        state.phase = .loading
        let localDownloadStore = localDownloadStore
        let downloadScope = state.downloadScope
        return .run { send in
            try await send(.downloadsResponse(apiResult { try localDownloadStore.list(downloadScope) }))
        }
        .cancellable(id: CancelID.load, cancelInFlight: true)
    }

    func confirmDelete(_ state: inout State) -> Effect<Action> {
        guard let download = state.deleteConfirmationItem else { return .none }
        state.deleteConfirmationItem = nil
        let localDownloadStore = localDownloadStore
        return .run { send in
            do {
                try localDownloadStore.delete(download.url)
                await send(.deleteResponse(.success(download.id)), animation: DSMotion.listDiff)
            } catch {
                guard !Task.isCancelled else { return }
                await send(.deleteResponse(.failure(Self.localStoreError(error))))
            }
        }
    }

    func confirmRename(_ state: inout State, newName: String) -> Effect<Action> {
        guard let download = state.renameItem else { return .none }
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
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

    func confirmBulkDelete(_ state: inout State) -> Effect<Action> {
        state.bulkDeletePhase = .idle
        let targets = state.downloads.filter { state.selectedDownloadIDs.contains($0.id) }
        guard !targets.isEmpty else { return .none }
        let localDownloadStore = localDownloadStore
        return .run { send in
            var deletedIDs: [LocalDownload.ID] = []
            for download in targets where (try? localDownloadStore.delete(download.url)) != nil {
                deletedIDs.append(download.id)
            }
            await send(.bulkDeleteResponse(deletedIDs), animation: DSMotion.listDiff)
        }
    }
}
