import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSettings
import Foundation
import Localization
import SwiftUI

extension OfflineTabFeature {
    func load(_ state: inout State) -> Effect<Action> {
        if state.downloads.isEmpty {
            state.phase = .loading
        }
        let localDownloadStore = localDownloadStore
        let downloadScope = state.downloadScope
        return .run { send in
            try await send(.downloadsResponse(apiResult { try localDownloadStore.list(downloadScope) }))
        }
        .cancellable(id: CancelID.load, cancelInFlight: true)
    }

    func resolveSharedFiles(pinnedPaths: [String], saved: [URL], cacheScope: String) -> Effect<Action> {
        let store = offlineFileStore.pinned(to: cacheScope)
        return .run { send in
            let kept = pinnedPaths.compactMap { path in
                store.localURLIgnoringStaleness(
                    OfflineDownloadsFeature.fileItem(from: OfflinePinnedRoot(path: path, isDirectory: false))
                )
            }
            await send(.shareResolved(kept + saved))
        }
    }

    func resolveLocalFile(of row: OfflineTableRow) -> Effect<Action> {
        let item = row.inspectorItem
        let offlineFileStore = offlineFileStore
        let localDownloadStore = localDownloadStore
        return .run { send in
            let resolved = await Task.detached(priority: .userInitiated) { () -> URL? in
                switch row {
                case .pinned where item.isDirectory: nil
                case .pinned: offlineFileStore.localURLIgnoringStaleness(item)
                case let .saved(download): localDownloadStore.exists(download.url) ? download.url : nil
                }
            }.value
            await send(.inspectedLocalFileResolved(rowID: row.id, resolved))
        }
        .cancellable(id: CancelID.inspectedLocalFile, cancelInFlight: true)
    }

    func confirmBulkDelete(_ state: inout State) -> Effect<Action> {
        state.bulkDeletePhase = .idle
        let pinnedPaths = state.selectedPinnedPaths.sorted()
        state.selectedPinnedPaths = []
        let pinnedRemoval: Effect<Action> = pinnedPaths.isEmpty
            ? .none
            : .send(.delegate(.pinnedSelectionRemovalConfirmed(paths: pinnedPaths)))
        let shown = Set(state.displayedDownloads.map(\.id))
        let targets = state.downloads.filter { state.selectedDownloadIDs.contains($0.id) && shown.contains($0.id) }
        guard !targets.isEmpty else {
            if !pinnedPaths.isEmpty {
                state.isSelecting = false
                state.clearSelection()
            }
            return pinnedRemoval
        }
        let localDownloadStore = localDownloadStore
        return .merge(pinnedRemoval, .run { send in
            var deletedIDs: [LocalDownload.ID] = []
            for download in targets where (try? localDownloadStore.delete(download.url)) != nil {
                deletedIDs.append(download.id)
            }
            await send(.bulkDeleteResponse(deletedIDs), animation: DSMotion.listDiff)
        })
    }
}
