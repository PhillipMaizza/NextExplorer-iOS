import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesShareLinks
import SwiftUI

struct BrowseShareLinkSheet: View {
    let store: StoreOf<BrowseFeature>
    let item: FileItem
    let onViewShares: () -> Void

    var body: some View {
        ItemShareLinkSheet(
            serverURL: store.serverURL,
            item: item,
            now: store.state.shareSheetNow,
            isWritable: store.state.isWritable(item),
            shouldCheckWritability: item.isDirectory || item.path != store.state.directoryPath,
            onViewShares: onViewShares
        )
    }
}

struct ItemShareLinkSheet: View {
    @State private var store: StoreOf<CreateShareLinkFeature>
    private let onViewShares: () -> Void

    init(
        serverURL: URL,
        item: FileItem,
        now: Date,
        isWritable: Bool = false,
        shouldCheckWritability: Bool = true,
        onViewShares: @escaping () -> Void
    ) {
        _store = State(initialValue: Store(
            initialState: CreateShareLinkFeature.State(
                serverURL: serverURL,
                itemName: item.name,
                itemPath: item.path,
                isDirectory: item.isDirectory,
                isWritable: isWritable,
                shouldCheckWritability: shouldCheckWritability,
                now: now
            )
        ) {
            CreateShareLinkFeature()
        })
        self.onViewShares = onViewShares
    }

    var body: some View {
        CreateShareLinkSheet(store: store, onViewShares: onViewShares)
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
