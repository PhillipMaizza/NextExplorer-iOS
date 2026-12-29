import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSettings
import FilesSupport
import Foundation
import NetworkClient
import ShareUploads
import SwiftUI

extension BrowseFeature {
    static func shownAccess(_ access: FileAccess, isNarrowed: Bool) -> FileAccess {
        guard isNarrowed else { return access }
        return FileAccess(
            canRead: access.canRead,
            canWrite: false,
            canUpload: false,
            canDelete: false,
            canShare: access.canShare,
            canDownload: access.canDownload,
            canCreateFolder: false,
            canCreateFile: false
        )
    }

    func offlineRemoval(of items: [FileItem], state: State) -> OfflineRemovalRequest? {
        let roots = offlineFileStore.pinned(to: state.cacheScope).pinnedRoots()
        let coveringRoot: (String) -> String? = { roots.coveringRoot(of: $0)?.path }
        guard let request = OfflineRemovalRequest.removing(
            items.map { (path: $0.id, name: $0.name) },
            pinnedPaths: state.offlinePinnedItemIDs,
            coveringRoot: coveringRoot
        ) else { return nil }
        guard state.isKeptOffline, !state.directoryPath.isEmpty,
              state.visibleItems.allSatisfy({ Self.isTakenOff($0.id, by: request.paths) }),
              let folder = OfflineRemovalRequest.removing(
                  [(path: state.directoryPath, name: state.title)],
                  pinnedPaths: Set(roots.map(\.path)),
                  coveringRoot: coveringRoot
              )
        else { return request }
        return OfflineRemovalRequest(paths: folder.paths, names: request.names, emptiedFolderName: state.title)
    }

    static func isTakenOff(_ id: String, by paths: [String]) -> Bool {
        paths.contains { id == $0 || id.hasPrefix($0 + "/") }
    }

    static func dropTakenOff(_ paths: [String], keeping stillKept: Set<String>, from state: inout State) {
        let countBefore = state.items.count
        state.items.removeAll { !stillKept.contains($0.id) && isTakenOff($0.id, by: paths) }
        if state.items.count != countBefore {
            state.selectedItemIDs.formIntersection(state.items.ids)
        }
    }
}
