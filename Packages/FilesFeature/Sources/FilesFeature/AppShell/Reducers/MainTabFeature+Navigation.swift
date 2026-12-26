import ComposableArchitecture
import CoreModels
import FilesSupport
import Foundation
import Localization
import NetworkClient
import ShareUploads

extension MainTabFeature {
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

    static func open(_ path: String, title: String, in state: inout State) -> Effect<Action> {
        guard PersonalSpace.receivedShareRoot(of: path) != nil else {
            state.selectedTab = .browse
            return .send(.browse(.directoryOpenRequested(path: path, title: title)))
        }
        state.selectedTab = .shared
        return .send(.sharedBrowse(.directoryOpenRequested(path: path, title: title)))
    }

    static func showInEnclosingFolder(_ path: String, in state: inout State) -> Effect<Action> {
        let shareRoot = PersonalSpace.receivedShareRoot(of: path)
        guard path != shareRoot else { return .send(.sharedWithMeRequested) }
        let folder = (path as NSString).deletingLastPathComponent
        let reveal = BrowseTabFeature.Action.itemRevealRequested(
            folder: folder,
            title: PersonalSpace.folderTitle(folder),
            itemID: path
        )
        guard shareRoot != nil else {
            state.selectedTab = .browse
            return .send(.browse(reveal))
        }
        state.selectedTab = .shared
        return .send(.sharedBrowse(reveal))
    }

    static let recentFoldersLimit = 10

    static func goToFolderPath(_ rawPath: String) -> String? {
        let path = rawPath.trimmingCharacters(in: CharacterSet(charactersIn: "/ ").union(.whitespacesAndNewlines))
        return path.isEmpty ? nil : path
    }
}
