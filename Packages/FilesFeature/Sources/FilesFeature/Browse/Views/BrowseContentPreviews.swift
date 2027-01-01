import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import Localization
import SampleData
import SwiftUI

extension BrowseFeature.State {
    static func preview(
        directoryPath: String = SampleName.documents,
        items: [FileItem] = [],
        mutate: (inout Self) -> Void = { _ in }
    ) -> Self {
        var state = Self(
            serverURL: SampleServer.url,
            directoryPath: directoryPath,
            title: L10n.Browse.navigationTitle
        )
        state.items = IdentifiedArray(uniqueElements: items)
        state.phase = items.isEmpty ? .idle : .loaded
        mutate(&state)
        return state
    }
}

@MainActor
private func browsePreview(
    directoryPath: String = SampleName.documents,
    configureClient: (inout FilesClient) -> Void = { _ in },
    mutateState: (inout BrowseFeature.State) -> Void = { _ in }
) -> some View {
    var state = BrowseFeature.State.preview(directoryPath: directoryPath)
    mutateState(&state)
    var client = FilesClient.previewValue
    configureClient(&client)
    let store = Store(initialState: state) {
        BrowseFeature()
    } withDependencies: {
        $0.filesClient = client
    }
    return NavigationStack {
        BrowseContentView(store: store)
            .navigationTitle(L10n.Browse.navigationTitle)
    }
}

let browsePreviewItems: [FileItem] = [
    FileItem(
        name: SampleName.projects,
        path: SampleName.documents,
        dateModified: Date(),
        size: 0,
        kind: FileItem.directoryKind
    ),
    FileItem(
        name: SampleName.budgetXLSX,
        path: SampleName.documents,
        dateModified: Date(),
        size: 44_000,
        kind: "xlsx"
    ),
    FileItem(
        name: SampleName.notesText,
        path: SampleName.documents,
        dateModified: Date(),
        size: 1_200,
        kind: "txt"
    ),
    FileItem(
        name: "cover.jpg",
        path: SampleName.documents,
        dateModified: Date(),
        size: 2_400_000,
        kind: "jpg",
        supportsThumbnail: true
    ),
]

private let browsePreviewEmptyAccess = FileAccess(
    canRead: true, canWrite: true, canUpload: true, canDelete: true, canShare: true, canDownload: true
)

#Preview("Browse: content") {
    browsePreview(mutateState: { $0.items = IdentifiedArray(uniqueElements: browsePreviewItems) })
}

#Preview("Browse: shown from its enclosing folder") {
    browsePreview(mutateState: {
        $0.items = IdentifiedArray(uniqueElements: browsePreviewItems)
        $0.highlightedItemID = browsePreviewItems[1].id
    })
}

#Preview("Browse: loading") {
    browsePreview(mutateState: { $0.phase = .loading })
}

#Preview("Browse: empty folder") {
    browsePreview(
        configureClient: { $0.browse = { _, path in
            BrowseResult(items: [], access: browsePreviewEmptyAccess, path: path)
        } }
    )
}

#Preview("Browse: error") {
    browsePreview(mutateState: { $0.phase = .failed(L10n.EmptyState.loadFailed) })
}

#Preview("Browse: no search results") {
    browsePreview(mutateState: {
        $0.search.searchQuery = "vacation"
        $0.search.searchResults = []
    })
}

#Preview("Browse: searching everywhere") {
    browsePreview(mutateState: {
        $0.search.searchQuery = "vacation"
        $0.search.searchScope = .everywhere
        $0.search.searchPhase = .loading
    })
}

#Preview("Browse: search failed") {
    browsePreview(mutateState: {
        $0.search.searchQuery = "vacation"
        $0.search.searchResults = []
        $0.search.searchPhase = .failed(L10n.Browse.searchFailed)
    })
}

#Preview("Browse: delete alert, linked shares") {
    browsePreview(mutateState: {
        $0.items = IdentifiedArray(uniqueElements: browsePreviewItems)
        $0.delete.phase = .confirming(.item(browsePreviewItems[1]), .loaded(DeleteImpact(shareCount: 2)))
    })
}

#Preview("Browse: delete alert, share check unavailable") {
    browsePreview(mutateState: {
        $0.items = IdentifiedArray(uniqueElements: browsePreviewItems)
        $0.delete.phase = .confirming(.item(browsePreviewItems[1]), .unavailable)
    })
}
