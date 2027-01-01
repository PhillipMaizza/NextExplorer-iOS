import CoreModels
import FilesSupport

extension BrowseFeature.State {
    var headerSubtitle: String? {
        #if os(macOS)
            isSearching || directoryPath.isEmpty ? nil : FolderContentSummary.text(for: filteredItems)
        #else
            nil
        #endif
    }

    var headerCrumbs: [PathCrumb] {
        let trail = PathCrumb.trail(for: directoryPath, title: title, shareName: shareName)
        return trail.count >= FolderContentSummary.minimumCrumbs ? trail : []
    }
}
