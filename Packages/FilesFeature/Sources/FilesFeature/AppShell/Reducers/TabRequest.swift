import CasePaths
import CoreModels
import FilesSupport
import FilesTransfers

@CasePathable
public enum TabRequest: Equatable, Sendable {
    case favoritesChanged
    case favoritesRemoved(paths: [String])
    case launchFolderToggleRequested(path: String)
    case launchFolderInfoRequested
    /// Files the user picked from the `+` menu, each already carrying its destination
    /// folder, for the app wide upload queue.
    case uploadRequested([PendingUpload])
    case downloadRequested([FileItem])
    case offlinePinRequested([FileItem])
    case offlineUnpinRequested(path: String)
    /// Mac: items placed in Finder through the save panel, for the download queue.
    case saveRequested([DownloadSaveRequest])
    /// "View in Shared" on the created share link sheet: switches to the Shared tab.
    case goToSharedTab
}
