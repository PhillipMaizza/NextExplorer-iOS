import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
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

    static func dropTakenOff(_ paths: [String], from state: inout State) {
        let stillKept = state.offlineItemIDs
        let countBefore = state.items.count
        state.items.removeAll { !stillKept.contains($0.id) && isTakenOff($0.id, by: paths) }
        if state.items.count != countBefore {
            state.selectedItemIDs.formIntersection(state.items.ids)
        }
    }

    static func sortedAlphabetically<T: DirectoryFirstSortable>(_ items: [T]) -> [T] {
        items.sorted { lhs, rhs in
            guard lhs.isDirectory == rhs.isDirectory else { return lhs.isDirectory }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    static func sorted(
        _ items: some Collection<FileItem>,
        by option: SortOption,
        direction: SortDirection,
        folderSizes: [FileItem.ID: Int64] = [:]
    ) -> [FileItem] {
        func size(_ item: FileItem) -> Int64 {
            item.isDirectory ? folderSizes[item.id] ?? 0 : item.size
        }
        return items.sorted { lhs, rhs in
            guard lhs.isDirectory == rhs.isDirectory else { return lhs.isDirectory }
            let isAscending: Bool
            switch option {
            case .name:
                let order = lhs.name.localizedCaseInsensitiveCompare(rhs.name)
                guard order != .orderedSame else { return false }
                isAscending = order == .orderedAscending
            case .size:
                guard size(lhs) != size(rhs) else { return false }
                isAscending = size(lhs) < size(rhs)
            case .dateModified:
                guard lhs.dateModified != rhs.dateModified else { return false }
                isAscending = lhs.dateModified < rhs.dateModified
            case .kind:
                let order = lhs.kind.localizedCaseInsensitiveCompare(rhs.kind)
                guard order != .orderedSame else { return false }
                isAscending = order == .orderedAscending
            }
            return direction == .ascending ? isAscending : !isAscending
        }
    }
}
