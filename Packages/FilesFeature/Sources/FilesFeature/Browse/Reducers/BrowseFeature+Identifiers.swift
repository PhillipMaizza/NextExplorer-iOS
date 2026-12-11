import CoreModels

extension BrowseFeature {
    public enum InfoSource: Equatable, Sendable {
        case browse
        case selection
        case preview
        case search(SearchResultItem?)
    }

    enum CancelID: Hashable {
        case search, searchVolumes, searchSavedItems, bulkDelete, transfer, googleDocsPointer, deleteImpact, load,
             preview, info, infoPermissions, sharedLinks,
             previewDeferredAction, folderSizes
        case prefetchChildren, prefetchFavorites, offlineAvailability, searchOnDevice, arrivalRecheck, newFileExtensions
        case favorite(String)
        case folderSort(String)
    }
}
