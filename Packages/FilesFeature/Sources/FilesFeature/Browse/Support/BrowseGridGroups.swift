import ComposableArchitecture
import CoreModels

struct BrowseGridGroups: Equatable {
    let items: IdentifiedArrayOf<FileItem>
    let folders: IdentifiedArrayOf<FileItem>
    let files: IdentifiedArrayOf<FileItem>

    init(items: IdentifiedArrayOf<FileItem>) {
        self.items = items
        folders = items.filter(\.isDirectory)
        files = items.filter { !$0.isDirectory }
    }
}

extension BrowseFeature.State {
    var gridGroups: BrowseGridGroups {
        BrowseGridGroups(items: displayedItems)
    }
}
