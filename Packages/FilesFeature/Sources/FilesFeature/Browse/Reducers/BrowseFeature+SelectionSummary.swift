import CoreModels
import FilesSupport
import Foundation

public extension BrowseFeature.State {
    struct SelectionSummary: Equatable {
        public let kinds: String
        public let totalSize: String?
        public let location: String?
        public let modified: ClosedRange<Date>?
    }

    @MainActor var selectionSummary: SelectionSummary {
        let items = selectedItems
        return SelectionSummary(
            kinds: Self.kinds(of: items),
            totalSize: totalSize(of: items),
            location: location(of: items),
            modified: Self.modified(of: items)
        )
    }

    private static func kinds(of items: [FileItem]) -> String {
        var titles: [String] = []
        for item in items {
            let title = item.kindTitle
            if !title.isEmpty, !titles.contains(title) {
                titles.append(title)
            }
        }
        return titles.formatted(.list(type: .and, width: .narrow))
    }

    @MainActor private func totalSize(of items: [FileItem]) -> String? {
        var total: Int64 = 0
        for item in items {
            if item.isDirectory {
                guard let size = folderSizes[item.id] else { return nil }
                total += size
            } else {
                total += item.size
            }
        }
        return FileSizeFormat.string(total)
    }

    private static func modified(of items: [FileItem]) -> ClosedRange<Date>? {
        var range: ClosedRange<Date>?
        for item in items where item.hasKnownDate {
            let date = item.dateModified
            range = range.map { min($0.lowerBound, date) ... max($0.upperBound, date) } ?? date ... date
        }
        return range
    }

    private func location(of items: [FileItem]) -> String? {
        let parents = Set(items.map(InspectorLocation.parent(of:)))
        guard parents.count == 1, let parent = parents.first else { return nil }
        return parent == directoryPath && !parent.isEmpty
            ? title
            : InspectorLocation.title(parent: parent)
    }
}
