import CoreModels
import DesignSystem
import FilesSupport
import SwiftUI

/// A search hit as a list row, for Browse and Favorites alike: its name, the matched line under it,
/// and what matched ("Contents, Line 12") when it is more than the name. When nothing matched inside
/// it, the line under the name says where it lives, as the web client does, with the size of a hit in the
/// folder on screen (`currentFolder`).
struct SearchResultRow: View {
    let result: SearchResultItem
    var knownItem: FileItem?
    var currentFolder: String?
    var isFavorite = false
    var serverURL: URL?
    var shouldShowThumbnails = false
    var matchedSource: PreviewMatchedSource?
    var isOpening = false

    private var shownItem: FileItem? {
        guard let knownItem, result.path == currentFolder else { return nil }
        return knownItem
    }

    var body: some View {
        FileRowView(
            name: result.name,
            isDirectory: result.isDirectory,
            subtitle: searchResultFinding(result) ?? place,
            lineLabel: searchResultFinding(result) == nil ? searchResultRowLabel(result) : nil,
            isFavorite: isFavorite,
            kind: result.displayKind,
            thumbnailFile: result.thumbnailFile,
            serverURL: serverURL,
            shouldShowThumbnails: shouldShowThumbnails,
            matchedSource: matchedSource,
            isOpening: isOpening
        )
    }

    private var place: String {
        let size = shownItem.flatMap { $0.isDirectory ? nil : FileSizeFormat.string($0.size) }
        return [searchResultPlace(result), size].compactMap(\.self).joined(separator: InspectorMetrics.separator)
    }
}

#Preview("Matches") {
    List {
        SearchResultRow(result: SearchResultItem(
            name: SampleName.budgetXLSX,
            path: SampleName.documents,
            kind: "file",
            isNameMatch: true
        ))
        SearchResultRow(result: SearchResultItem(
            name: SampleName.notesMarkdown, path: SampleName.documents, kind: "file",
            matchLine: "    budget for the trip", matchLineNumber: 12, isContentMatch: true
        ))
        SearchResultRow(result: SearchResultItem(
            name: "budget-plan.md", path: SampleName.documents, kind: "file",
            matchLine: "budget", matchLineNumber: 1, isNameMatch: true, isContentMatch: true
        ))
        SearchResultRow(
            result: SearchResultItem(name: "Budgets", path: "", kind: "dir", isNameMatch: true),
            isFavorite: true
        )
    }
}

#Preview("Instant match") {
    List {
        SearchResultRow(result: SearchResultItem(
            name: SampleName.budgetXLSX,
            path: SampleName.documents,
            kind: "file"
        ))
    }
}

#Preview("In the folder on screen") {
    List {
        SearchResultRow(
            result: SearchResultItem(name: SampleName.budgetXLSX, path: SampleName.documents, kind: "file"),
            knownItem: FileItem(
                name: SampleName.budgetXLSX,
                path: SampleName.documents,
                dateModified: .now,
                size: 48_000,
                kind: "xlsx"
            ),
            currentFolder: SampleName.documents
        )
    }
}
