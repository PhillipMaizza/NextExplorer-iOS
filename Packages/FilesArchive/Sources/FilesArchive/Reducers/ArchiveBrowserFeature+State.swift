import CoreModels
import FilesArchiveReader
import FilesSupport
import Foundation

extension ArchiveBrowserFeature.State {
    var crumbs: [String] {
        [archive.name] + path + (entry.map { [($0.path as NSString).lastPathComponent] } ?? [])
    }

    var isAtRoot: Bool {
        path.isEmpty && entry == nil
    }

    var canExtract: Bool {
        source == .server && openedIndex.map { !files[$0].isEncrypted } ?? true
    }

    var extractPaths: [String]? {
        entry.map { [$0.path] } ?? (path.isEmpty ? nil : [inside])
    }

    var highlightedEntry: ArchiveListingEntry? {
        entries.first { $0.path == highlightedPath }
    }

    func highlight(movedBy step: Int) -> String? {
        TableCursor.moved(from: highlightedPath, by: step, in: entries.map(\.path))
    }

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
