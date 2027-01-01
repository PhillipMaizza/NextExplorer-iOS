import ComposableArchitecture
import CoreModels
import Foundation
import Localization
import NetworkClient
import ShareUploads

extension MainTabFeature {
    static func finishDeviceSave(
        _ summary: DownloadQueueFeature.FinishSummary,
        state: inout State
    ) -> Effect<Action> {
        #if os(macOS)
            return .none
        #else
            if !summary.shareURLs.isEmpty {
                state.pendingShare = KeptFilesShare(urls: (state.pendingShare?.urls ?? []) + summary.shareURLs)
            }
            if !summary.exportURLs.isEmpty {
                state.pendingExportURLs += summary.exportURLs
            } else if summary.shareURLs.isEmpty, summary.failedCount == 0, summary.photosCount > 0 {
                state.downloadToast = L10n.DownloadQueue.savedToPhotos
            }
            return .none
        #endif
    }

    func queueDeferredShares(_ state: State) -> Effect<Action> {
        let accountID = state.settings.uploadDefaults.accountID
        let shareUploads = shareUploads
        let uuid = uuid
        return .run { send in
            let kept = shareUploads.pendingDeferred(accountID)
            guard !kept.isEmpty else { return }
            await send(.uploads(.enqueue(kept.map {
                PendingUpload(
                    id: UUID(uuidString: $0.id) ?? uuid(), fileURL: $0.fileURL, fileName: $0.fileName,
                    destination: $0.destination
                )
            })))
        }
    }

    static func trashFolderUp(_ state: State) -> Effect<Action> {
        guard let folder = state.trash.folder else { return .none }
        return .send(.trash(.folder(folder.canGoUp ? .presented(.upTapped) : .dismiss)))
    }

    static func refreshTrashIfLoaded(_ state: State) -> Effect<Action> {
        state.trash.phase.hasLoaded ? .send(.trash(.refreshPulled)) : .none
    }

    static func open(_ path: String, title: String, in state: inout State) -> Effect<Action> {
        guard ReceivedShareSpace.shareRoot(of: path) != nil else {
            state.selectedTab = .browse
            return .send(.browse(.directoryOpenRequested(path: path, title: title)))
        }
        state.selectedTab = .shared
        return .send(.sharedBrowse(.directoryOpenRequested(path: path, title: title)))
    }

    static let recentFoldersLimit = 10

    static func goToFolderPath(_ rawPath: String) -> String? {
        let path = rawPath.trimmingCharacters(in: CharacterSet(charactersIn: "/ ").union(.whitespacesAndNewlines))
        return path.isEmpty ? nil : path
    }
}
