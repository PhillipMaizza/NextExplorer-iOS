import CoreModels
import Foundation

public extension FileItem {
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
