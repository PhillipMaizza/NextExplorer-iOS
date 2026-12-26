import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesArchive
import FilesClient
import FilesPermissions
import FilesPreview
import FilesSettings
import FilesSupport
import FilesTransfers
import FolderPickerFeature
import Foundation
import NetworkClient
import ShareUploads
import SwiftUI

/// One directory listing. The root browse screen and every pushed subfolder are the
/// same feature, scoped to a different `directoryPath`. Drilling into a folder is
/// signaled via `delegate(.openFolder)`/`delegate(.openPath)` rather than owning its own
/// navigation stack: `BrowseTabFeature` owns the single flat `StackState` all pushes land on.
@Reducer
public struct BrowseFeature {
    public enum Action: Equatable, Sendable {
        case onAppear
        case refreshButtonTapped
        case failureDetailsButtonTapped
        /// Recompute which visible items are available offline (from the offline store), off the
        /// main actor. Sent on appear and when a download finishes.
        case offlineAvailabilityRequested
        case offline(BrowseOfflineFeature.Action)
        /// Pin the item for offline use, or unpin it when the user pinned it already. An item that is
        /// offline only through a pinned parent folder does nothing.
        case offlineToggleButtonTapped(FileItem)
        /// A screen above this one took `paths` off the device: an Offline tab screen stops listing them.
        case keptItemsRemoved(paths: [String])
        case itemsResponse(Result<BrowseResult, FilesClientError>)
        case favoritesResponse([Favorite])
        /// The saved listing read off the main actor for an offline failure, `nil` when none is stored.
        case offlineListingResolved(CachedDirectory?, FilesClientError)
        /// The saved listing read off the main actor to paint a first load, `nil` when none is stored.
        case cachedListingPainted(CachedDirectory)
        /// The listing kept with a pinned folder, read for an Offline tab screen; `nil` when none is kept.
        case keptListingResolved(CachedDirectory?)
        case serverFeaturesResponse(ServerFeatures)
        case folderSizes(BrowseFolderSizesFeature.Action)
        case folderSizeRefreshButtonTapped(FileItem.ID)
        case personalSpaceButtonTapped
        case trashButtonTapped
        case rowButtonTapped(FileItem)
        case search(BrowseSearchFeature.Action)
        case folderCategoryToggled(FileCategory)
        case folderFilterCleared
        case searchResultButtonTapped(SearchResultItem)
        case searchResultInspected(SearchResultItem)
        case sortOptionChanged(SortOption)
        case sortDirectionChanged(SortDirection)
        case sortChanged(SortOption, SortDirection)
        case folderSortSaved(path: String, FolderSort)
        case renameButtonTapped(FileItem)
        case deleteButtonTapped(FileItem)
        case favoriteToggleButtonTapped(FileItem)
        case launchFolderToggled(FileItem)
        case launchFolderBadgeTapped
        case favoriteToggleResponse(Result<FavoriteToggleResult, FilesClientError>)
        case renameCancelled
        case renameSheetChanged(FileItem?)
        case renameConfirmed(String)
        /// "Open" tapped on the download toast while a preview cover is up: dismiss the cover,
        /// then jump to the Downloads tab once it's gone.
        case previewDownloadsToastButtonTapped
        /// "View in Shared" tapped on the created share link sheet while a preview cover is up.
        case goToSharedTabFromPreview
        case shareTargetChanged(FileItem?)
        case presentedChanged(BrowsePresentation?)
        case toastRaised(BrowseToastSlot.Kind)
        case toastDismissed
        /// A message from the inspector or its menus: the Mac shows it in the screen's toast, the iPad in `padToast`.
        case inspectorToastRaised(BrowseToastSlot.Kind)
        case padToastDismissed
        case renameResponse(Result<RenameResult, FilesClientError>)
        case newFolderButtonTapped
        case newFileButtonTapped
        case newFolderConfirmed(String)
        case newFileConfirmed(String)
        case newItem(BrowseNewItemFeature.Action)
        /// Confirm came from a full screen preview: dismiss the cover, then delete after a
        /// short settle so the list row animates out where the user can see it.
        case deleteConfirmedFromPreview(permanent: Bool)
        /// Delete Permanently on a confirmation that would otherwise move the item to the trash.
        case delete(BrowseDeleteFeature.Action)
        case extractButtonTapped(FileItem, entryPaths: [String]? = nil)
        case extractHereButtonTapped(FileItem)
        case archivePasswordSubmitted(String)
        case archivePasswordCancelled
        case compressButtonTapped(FileItem)
        case compressSelectionButtonTapped
        case archive(BrowseArchiveFeature.Action)
        case downloadButtonTapped(FileItem)
        case searchResultEnclosingFolderButtonTapped(SearchResultItem)
        /// Rows dragged in from another Browse window, moved into `destination`.
        case itemsDroppedFromOtherWindow([FileItem], destination: String)
        case selectModeToggled
        case preferenceToggled(UserPreferenceKey, Bool)
        case itemSelectionToggled(FileItem.ID)
        /// A finger slide across the listing in select mode picked this selection.
        case selectionSwept(Set<FileItem.ID>)
        case selectAllButtonTapped
        case deselectAllButtonTapped
        case bulkDeleteButtonTapped
        case bulkDeleteCancelButtonTapped
        case bulkDeleteConfirmed(permanent: Bool)
        case keptDeletePermanentlyConfirmed
        case bulkFavoriteButtonTapped
        case bulkFavoriteResponse(BulkFavoriteToggleResult)
        case bulkDownloadButtonTapped
        case bulkDownloadChoiceMade(BulkDownloadChoice?)
        #if os(iOS)
            case bulkDownloadSaved(BulkDownloadChoice, to: DeviceSaveDestination)
        #endif
        /// Share on device content: the kept copies of these files go to the system share sheet.
        case keptShareButtonTapped([FileItem])
        case keptShareResolved([URL])
        case keptShareDismissed
        /// Pins every selected item that is not offline yet; when all of them are, unpins the ones
        /// the user pinned. Items offline only through a parent folder are left alone.
        case bulkOfflineButtonTapped
        case uploads(BrowseUploadsFeature.Action)
        case copyButtonTapped(FileItem)
        case moveButtonTapped(FileItem)
        case copyToButtonTapped(FileItem)
        case copySelectionToButtonTapped
        case bulkCopyButtonTapped
        case bulkMoveButtonTapped
        case clipboardCleared
        case pasteButtonTapped(keepItemsAfterCopy: Bool)
        case pasteIntoButtonTapped(FileItem, keepItemsAfterCopy: Bool)
        /// Keyboard driven actions for the Mac file table, acting on whatever rows are selected
        /// there (tracked in `selectedItemIDs` without entering select mode).
        case tableSelectionChanged(Set<FileItem.ID>)
        /// The listing now holds the file a search sent the user to: select it, scroll to it, open it.
        case revealItemShown(FileItem.ID)
        case scrollTargetShown
        case revealHighlightEnded
        case copySelectionButtonTapped
        case cutSelectionButtonTapped
        /// Copies the selection into its own folder; the server names the copies "Name (2)".
        case duplicateSelectionButtonTapped
        case undoButtonTapped
        case undoResponse(Result<FileUndoEntry, FilesClientError>)
        case redoButtonTapped
        case redoResponse(Result<FileUndoEntry, FilesClientError>)
        case deleteSelectionButtonTapped
        case renameSelectionButtonTapped
        case infoSelectionButtonTapped
        /// Mac: rows dragged onto a folder row in the same listing move into it.
        case itemsDroppedOnFolder(ids: [FileItem.ID], folder: FileItem)
        case transfer(BrowseTransferFeature.Action)
        case retryTransferButtonTapped
        case inspector(BrowseInspectorFeature.Action)
        #if os(iOS)
            case versionsButtonTapped(FileItem)
            case versionsClosed
            case infoSheetVersions(VersionsFeature.Action)
        #endif
        case inspectorVersions(VersionsFeature.Action)
        case permissionsButtonTapped(FileItem)
        case permissions(PresentationAction<PermissionsFeature.Action>)
        case officeEditor(PresentationAction<OfficeEditorFeature.Action>)
        case archiveBrowser(PresentationAction<ArchiveBrowserFeature.Action>)
        case previewDismissed
        case preview(BrowsePreviewFeature.Action)
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case openFolder(FileItem)
            case openPath(path: String, title: String)
            case revealInFolder(path: String, title: String, itemID: FileItem.ID)
            case favoritesChanged
            case launchFolderToggleRequested(path: String)
            case launchFolderInfoRequested
            /// Files the user picked from the `+` menu, each already carrying its destination
            /// folder: bubbled up to `MainTabFeature`'s app wide upload queue.
            case uploadRequested([PendingUpload])
            /// Items handed to `MainTabFeature`'s app wide download queue.
            case downloadRequested([FileItem])
            /// Items pinned for offline use, handed to the offline engine in `MainTabFeature`.
            case offlinePinRequested([FileItem])
            case offlineUnpinRequested(path: String)
            /// Mac: items placed in Finder through the save panel, for the same queue.
            case saveRequested([DownloadSaveRequest])
            /// A copy/move just changed what's on the server. `BrowseTabFeature` refetches
            /// the whole live navigation stack so both the source and destination listings
            /// reflect the new state.
            case directoryContentsChanged
            /// The "Open" button on the download success toast: switches to the Downloads
            /// tab so the user can see where the file landed.
            case openDownloadsButtonTapped
            /// "Open Trash" on the toast after a delete moved items to the trash.
            case openTrashButtonTapped
            /// "View in Shared" on the created share link sheet: switches to the Shared tab.
            case goToSharedTab
            /// An Offline tab screen took its own folder off the device with its last items: the
            /// parent closes it and drops `removedPaths` from the screens below.
            case keptFolderEmptied(removedPaths: [String])
            case previewClosed
            case renamed
            case removed
            case contentsChanged(FolderContentsChange)
            case listingAnswered(ListingAnswer)
        }

        public enum ListingAnswer: Equatable, Sendable {
            case ok
            case notFound
        }
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.cameraAccess) var cameraAccess
    @Dependency(\.cacheScope) var cacheScopeSource
    @Dependency(\.directoryCacheStore) var directoryCacheStore
    @Dependency(\.jsonCacheStore) var jsonCacheStore
    static let personalSpaceCacheNamespace = "personalSpace"
    static let userVolumesCacheNamespace = "userVolumes"
    static let versionsCacheNamespace = "versions"
    static let folderSizeModeCacheNamespace = "folderSizeMode"
    static let archiveExtensionsCacheNamespace = "archiveExtensions"
    static let officeExtensionsCacheNamespace = "officeExtensions"
    @Dependency(\.continuousClock) var clock
    @Dependency(\.date) var date
    @Dependency(\.launchFolders) var launchFolders
    @Dependency(\.offlineFileStore) var offlineFileStore
    @Dependency(\.connectivity) var connectivity
    @Dependency(\.saveLocationPicker) var saveLocationPicker

    public var body: some ReducerOf<Self> {
        mirroringToasts(of: browsing)
            .onChange(of: \.offlineHitOutsideListing) { _, id in
                Reduce { _, _ in .send(.offline(.previewHitChanged(id))) }
            }
    }
}
