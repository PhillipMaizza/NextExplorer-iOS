import CoreModels

extension BrowseFeature {
    public enum InfoSource: Equatable, Sendable {
        case browse
        case selection
        case preview
        case search(SearchResultItem?)
    }

    enum CancelID: Hashable {
        case search, searchVolumes, searchSavedItems, bulkDelete, transfer, deleteImpact, load,
             info, infoPermissions, sharedLinks,
             previewDeferredAction, folderSizes
        case prefetchChildren, prefetchFavorites, offlineAvailability, searchOnDevice, arrivalRecheck,
             newFileExtensions,
             revealHighlight
        case favorite(String)
        case folderSort(String)
    }
}
