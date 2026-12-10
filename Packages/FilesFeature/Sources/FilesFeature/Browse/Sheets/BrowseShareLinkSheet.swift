import ComposableArchitecture
import CoreModels
import DesignSystem
import SwiftUI

struct BrowseShareLinkSheet: View {
    let store: StoreOf<BrowseFeature>
    let item: FileItem
    let onViewShares: () -> Void

    var body: some View {
        ItemShareLinkSheet(
            serverURL: store.serverURL,
            item: item,
            isWritable: store.state.isWritable(item),
            shouldCheckWritability: item.isDirectory || item.path != store.state.directoryPath,
            onViewShares: onViewShares
        )
    }
}

struct ItemShareLinkSheet: View {
    @Dependency(\.date) private var date
    let serverURL: URL
    let item: FileItem
    var isWritable = false
    var shouldCheckWritability = true
    let onViewShares: () -> Void

    var body: some View {
        CreateShareLinkSheet(
            store: Store(
                initialState: CreateShareLinkFeature.State(
                    serverURL: serverURL,
                    itemName: item.name,
                    itemPath: item.path,
                    isDirectory: item.isDirectory,
                    isWritable: isWritable,
                    shouldCheckWritability: shouldCheckWritability,
                    now: date.now
                )
            ) {
                CreateShareLinkFeature()
            },
            onViewShares: onViewShares
        )
    }
}

#Preview("Share link") {
    Color.clear.sheet(isPresented: .constant(true)) {
        BrowseShareLinkSheet(
            store: Store(initialState: BrowseFeature.State.preview(items: browsePreviewItems)) {
                BrowseFeature()
            } withDependencies: {
                $0.filesClient = .previewValue
            },
            item: browsePreviewItems[1],
            onViewShares: {}
        )
    }
}
