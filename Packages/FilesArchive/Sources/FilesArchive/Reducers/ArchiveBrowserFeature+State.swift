import CoreModels
import FilesArchiveReader
import FilesSupport

extension ArchiveBrowserFeature.State {
    var tableItems: [FileItem] {
        FileItem.sorted(entries.map(\.fileItem), by: sortOption, direction: sortDirection)
    }

    func entry(for item: FileItem) -> ArchiveListingEntry? {
        entries.first { $0.path == item.id }
    }

    var pathCrumbs: [PathCrumb] {
        path.isEmpty
            ? []
            : ([archive.name] + path).enumerated().map {
                PathCrumb(title: $0.element, path: path.prefix($0.offset).joined(separator: "/"))
            }
    }

    var files: [ArchiveListingEntry] {
        entries.filter { !$0.isDirectory }
    }

    var openedIndex: Int? {
        entry.flatMap { opened in files.firstIndex { $0.path == opened.path } }
    }
}
