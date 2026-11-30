import ComposableArchitecture
import CoreModels
import DesignSystem
import SwiftUI

struct BrowseShareLinkSheet: View {
    @Dependency(\.date) private var date
    let store: StoreOf<BrowseFeature>
    let item: FileItem
    let onViewShares: () -> Void

    var body: some View {
        CreateShareLinkSheet(
            store: Store(
                initialState: CreateShareLinkFeature.State(
                    serverURL: store.serverURL,
                    itemName: item.name,
                    itemPath: item.path,
                    isDirectory: item.isDirectory,
                    isWritable: store.state.isWritable(item),
                    shouldCheckWritability: item.isDirectory || item.path != store.state.directoryPath,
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
