import CoreModels
import Foundation

public extension FileItem {
    static func sorted(
        _ items: some Collection<FileItem>,
        by option: SortOption,
        direction: SortDirection,
        folderSizes: [FileItem.ID: Int64] = [:]
    ) -> [FileItem] {
        switch option {
        case .name:
            sorted(items, direction, byText: \.name)
        case .size:
            sorted(items, direction) { $0.isDirectory ? folderSizes[$0.id] ?? 0 : $0.size }
        case .dateModified:
            sorted(items, direction, by: \.dateModified)
        case .kind:
            sorted(items, direction, byText: \.kind)
        }
    }

    private static func sorted(
        _ items: some Collection<FileItem>,
        _ direction: SortDirection,
        byText text: (FileItem) -> String
    ) -> [FileItem] {
        let wanted = direction == .ascending ? ComparisonResult.orderedAscending : .orderedDescending
        return items.sorted { lhs, rhs in
            guard lhs.isDirectory == rhs.isDirectory else { return lhs.isDirectory }
            return text(lhs).localizedCaseInsensitiveCompare(text(rhs)) == wanted
        }
    }

    private static func sorted(
        _ items: some Collection<FileItem>,
        _ direction: SortDirection,
        by key: (FileItem) -> some Comparable
    ) -> [FileItem] {
        let items = Array(items)
        let keys = items.map(key)
        let folders = items.map(\.isDirectory)
        return items.indices
            .sorted { lhs, rhs in
                guard folders[lhs] == folders[rhs] else { return folders[lhs] }
                return direction == .ascending ? keys[lhs] < keys[rhs] : keys[rhs] < keys[lhs]
            }
            .map { items[$0] }
    }
}
