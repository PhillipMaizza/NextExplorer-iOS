import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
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
    public enum InfoSource: Equatable, Sendable {
        case browse
        case selection
        case preview
        case search(SearchResultItem?)
    }

    public enum Action: Equatable, Sendable {
        case onAppear
        case refreshButtonTapped
        /// Recompute which visible items are available offline (from the offline store), off the
        /// main actor. Sent on appear and when a download finishes.
        case computeOfflineAvailability
        /// The results changed, or what is kept offline did: find which results are on the device.
        case computeSearchOnDevice
        case searchOnDeviceComputed(Set<String>)
        case offlineAvailabilityComputed(all: Set<String>, pinned: Set<String>)
        /// Pin the item for offline use, or unpin it when the user pinned it already. An item that is
        /// offline only through a pinned parent folder does nothing.
        case offlineToggleTapped(FileItem)
        case offlineRemovalConfirmed
        case offlineRemovalCancelled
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
        case folderSizesResponse(attempt: Int, [FileItem.ID: FolderSize])
        case folderSizesDue(attempt: Int)
        case folderSizeRefreshTapped(FileItem.ID)
        case folderSizeRefreshResponse(FileItem.ID, Result<FolderSize, FilesClientError>)
        case folderSizesUnavailable
        case personalSpaceTapped
        case trashTapped
        case rowTapped(FileItem)
        case searchQueryChanged(String)
        case searchScopeChanged(SearchScope)
        case searchCategoryToggled(FileCategory)
        case searchFilterCleared
        case folderCategoryToggled(FileCategory)
        case folderFilterCleared
        case searchResultTapped(SearchResultItem)
        case searchResultInspected(SearchResultItem)
        case searchShowMoreTapped
        /// Retry under a search that could not answer: asks again at once.
        case searchRetryTapped
        /// The listings saved below the search's folder, read off the main actor.
        case searchSavedItemsLoaded([FileItem])
        case searchResultsResponse(Result<SearchPage, FilesClientError>, term: String)
        case searchElsewhereResponse(Result<SearchPage, FilesClientError>, term: String)
        case searchVolumesResponse(Result<SearchPage, FilesClientError>, term: String)
        case searchVolumesShowMoreTapped
        case sortOptionChanged(SortOption)
        case sortDirectionChanged(SortDirection)
        case sortChanged(SortOption, SortDirection)
        case folderSortSaved(path: String, FolderSort)
        case renameTapped(FileItem)
        case deleteTapped(FileItem)
        case favoriteToggleButtonTapped(FileItem)
        case launchFolderToggled(FileItem)
        case favoriteToggleResponse(Result<FavoriteToggleResult, FilesClientError>)
        case renameCancelled
        case renameConfirmed(String)
        /// "Open" tapped on the download toast while a preview cover is up: dismiss the cover,
        /// then jump to the Downloads tab once it's gone.
        case openDownloadsFromPreview
        /// "View in Shared" tapped on the created share link sheet while a preview cover is up.
        case goToSharedTabFromPreview
        case shareTargetChanged(FileItem?)
        case renameResponse(Result<RenameResult, FilesClientError>)
        case newFolderTapped
        case newFolderCancelled
        case newFolderConfirmed(String)
        case newFolderResponse(Result<FileItem, FilesClientError>)
        case newFileTapped
        case newFileCancelled
        case newFileConfirmed(String)
        case newFileExtensionsLoaded([String])
        case newFileResponse(Result<FileItem, FilesClientError>)
        case deleteCancelled
        case deleteConfirmed
        /// Confirm came from a full screen preview: dismiss the cover, then delete after a
        /// short settle so the list row animates out where the user can see it.
        case deleteConfirmedFromPreview
        /// Delete Permanently on a confirmation that would otherwise move the item to the trash.
        case deletePermanentlyConfirmed(fromPreview: Bool)
        /// The prompt about items the trash refused: delete them for good, or leave them.
        case keptDeletePermanentlyConfirmed
        case keptDeleteDismissed
        case deleteImpactResponse(Result<DeleteImpact, FilesClientError>)
        case deleteResponse(Result<DeleteResult, FilesClientError>)
        case extractTapped(FileItem, entryPaths: [String]? = nil)
        case extractHereTapped(FileItem)
        case extractResponse(Result<[FileItem], FilesClientError>)
        case archivePasswordRequired(ArchivePasswordPrompt)
        case archivePasswordSubmitted(String)
        case archivePasswordCancelled
        case compressTapped(FileItem)
        case compressSelectionTapped
        case compressResponse(Result<FileItem, FilesClientError>)
        case downloadTapped(FileItem)
        /// Files staged without the review sheet: a Mac drop or pick, or files shared from another
        /// app when Settings says to upload them to the default folder without asking.
        case directUploadStaged([PickedFile], destination: String, requested: Int)
        case searchResultEnclosingFolderTapped(SearchResultItem)
        /// Files dropped on a folder row (Finder on a Mac, the Files app on an iPad).
        case filesDroppedOnFolder([URL], folder: FileItem)
        /// Rows dragged in from another Browse window, moved into `destination`.
        case itemsDroppedFromOtherWindow([FileItem], destination: String)
        case selectModeToggled
        case preferenceToggled(UserPreferenceKey, Bool)
        case itemSelectionToggled(FileItem.ID)
        /// A finger slide across the listing in select mode picked this selection.
        case selectionSwept(Set<FileItem.ID>)
        case selectAllTapped
        case deselectAllTapped
        case bulkDeleteTapped
        case bulkDeleteCancelled
        case bulkDeleteConfirmed
        case bulkDeletePermanentlyConfirmed
        case bulkDeleteProgressed(Double)
        case bulkDeleteCancelTapped
        case bulkDeleteResponse(Result<DeleteResult, FilesClientError>)
        case bulkFavoriteTapped
        case bulkFavoriteResponse(BulkFavoriteToggleResult)
        case bulkDownloadTapped
        case bulkDownloadChoiceMade(BulkDownloadChoice?)
        #if os(iOS)
            case bulkDownloadSaved(BulkDownloadChoice, to: DeviceSaveDestination)
        #endif
        /// Share on device content: the kept copies of these files go to the system share sheet.
        case keptShareTapped([FileItem])
        case keptShareResolved([URL])
        case keptShareDismissed
        /// Pins every selected item that is not offline yet; when all of them are, unpins the ones
        /// the user pinned. Items offline only through a parent folder are left alone.
        case bulkOfflineTapped
        case beginUpload(UploadReviewFeature.PickSource)
        /// Files another app shared in: opens the upload review here, or adds them to one already open.
        case receiveSharedFiles([URL])
        /// Shared files that go through the review sheet, starting in Settings' default folder.
        case reviewSharedFiles([URL], startingAt: String?)
        case uploadReview(PresentationAction<UploadReviewFeature.Action>)
        case copyTapped(FileItem)
        case moveTapped(FileItem)
        case copyToTapped(FileItem)
        case copySelectionToTapped
        case bulkCopyTapped
        case bulkMoveTapped
        case clipboardCleared
        case pasteTapped(keepItemsAfterCopy: Bool)
        case pasteIntoTapped(FileItem, keepItemsAfterCopy: Bool)
        /// Keyboard driven actions for the Mac file table, acting on whatever rows are selected
        /// there (tracked in `selectedItemIDs` without entering select mode).
        case tableSelectionChanged(Set<FileItem.ID>)
        /// The listing now holds the file a search sent the user to: select it, scroll to it, open it.
        case revealItemShown(FileItem.ID)
        case scrollTargetShown
        case copySelectionTapped
        case cutSelectionTapped
        /// Copies the selection into its own folder; the server names the copies "Name (2)".
        case duplicateSelectionTapped
        /// Reverses the last recorded file operation (⌘Z).
        case undoTapped
        case undoResponse(Result<FileUndoEntry, FilesClientError>)
        case redoTapped
        case redoResponse(Result<FileUndoEntry, FilesClientError>)
        case deleteSelectionTapped
        case renameSelectionTapped
        case infoSelectionTapped
        /// Mac: rows dragged onto a folder row in the same listing move into it.
        case itemsDroppedOnFolder(ids: [FileItem.ID], folder: FileItem)
        case retryTransferTapped
        case transferConflictCheckResponse(Result<[FileItem], FilesClientError>)
        case transferConflictResolved(TransferConflictChoice?)
        case transferProgressed(Double)
        case transferCancelTapped
        case transferResponse(Result<TransferOutcome, FilesClientError>)
        case destinationPicker(PresentationAction<DestinationPickerFeature.Action>)
        case infoTapped(FileItem)
        #if os(iOS)
            case versionsTapped(FileItem)
            case versionsClosed
        #endif
        case permissionsTapped(FileItem)
        case permissions(PresentationAction<PermissionsFeature.Action>)
        case officeEditor(PresentationAction<OfficeEditorFeature.Action>)
        case archiveBrowser(PresentationAction<ArchiveBrowserFeature.Action>)
        case previewWithoutEditorTapped(FileItem)
        case infoDismissed
        case infoMetadataResponse(Result<FileMetadata, FilesClientError>)
        case infoUsageResponse(Result<StorageUsage, FilesClientError>)
        case previewDismissed
        case previewEditTapped(FileItem)
        case previewEditorClosed
        case previewFileResponse(Result<URL, FilesClientError>)
        case textContentResponse(Result<String, FilesClientError>)
        case openInBrowserTapped(FileItem)
        case googleDocsPointerResponse(item: FileItem, Result<URL, FilesClientError>)
        case textSaveTapped(String)
        case textContentRetryTapped
        case textSaveResponse(path: String, result: Result<String, FilesClientError>)
        case textSaveOverwriteTapped
        case textSaveReloadTapped
        case textSaveConflictDismissed
        case textPreview(TextPreviewAction)
        case gallery(GalleryAction)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case openFolder(FileItem)
            case openPath(path: String, title: String)
            case revealInFolder(path: String, title: String, itemID: FileItem.ID)
            case favoritesChanged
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
            case openDownloadsTapped
            /// "Open Trash" on the toast after a delete moved items to the trash.
            case openTrashTapped
            /// "View in Shared" on the created share link sheet: switches to the Shared tab.
            case goToSharedTab
            /// An Offline tab screen took its own folder off the device with its last items: the
            /// parent closes it and drops `removedPaths` from the screens below.
            case keptFolderEmptied(removedPaths: [String])
        }
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.cacheScope) var cacheScopeSource
    @Dependency(\.directoryCacheStore) var directoryCacheStore
    @Dependency(\.jsonCacheStore) var jsonCacheStore
    static let personalSpaceCacheNamespace = "personalSpace"
    static let userVolumesCacheNamespace = "userVolumes"
    static let folderSizeModeCacheNamespace = "folderSizeMode"
    static let archiveExtensionsCacheNamespace = "archiveExtensions"
    static let officeExtensionsCacheNamespace = "officeExtensions"
    @Dependency(\.continuousClock) var clock
    @Dependency(\.date) var date
    @Dependency(\.uploadStaging) var uploadStaging
    @Dependency(\.uploadDefaults) var uploadDefaults
    @Dependency(\.launchFolders) var launchFolders
    @Dependency(\.openURL) var openURL
    @Dependency(\.offlineFileStore) var offlineFileStore
    @Dependency(\.connectivity) var connectivity
    @Dependency(\.saveLocationPicker) var saveLocationPicker
    /// Internal (not private) so the effect helpers extracted into `BrowseFeature+*.swift`
    /// can reference these cancel ids across files.
    enum CancelID: Hashable {
        case search, searchVolumes, searchSavedItems, bulkDelete, transfer, googleDocsPointer, deleteImpact, load,
             preview, info,
             previewDeferredAction, folderSizes
        case prefetchChildren, prefetchFavorites, offlineAvailability, searchOnDevice, arrivalRecheck, newFileExtensions
        /// Per path, so spamming one item's star collapses to a single in flight toggle
        /// (the latest tap wins) while other items toggle independently.
        case favorite(String)
        case folderSort(String)
    }

    public init() {}

    public var body: some ReducerOf<Self> {
        CombineReducers {
            Reduce(reduceListing)
            Reduce(reduceSearch)
            Reduce(reduceItemActions)
            Reduce(reduceSelection)
            Reduce(reduceMoves)
            Reduce(reduceInfo)
            Reduce(reducePreviewChrome)
            Reduce(reduceFolderSizes)
            Reduce(reduceLaunchFolder)
        }
        .ifLet(\.$destinationPicker, action: \.destinationPicker) {
            DestinationPickerFeature()
        }
        .ifLet(\.$uploadReview, action: \.uploadReview) {
            UploadReviewFeature()
        }
        .ifLet(\.$permissions, action: \.permissions) {
            PermissionsFeature()
        }
        .ifLet(\.$officeEditor, action: \.officeEditor) {
            OfficeEditorFeature()
        }
        .ifLet(\.$archiveBrowser, action: \.archiveBrowser) {
            ArchiveBrowserFeature()
        }
        .onChange(of: \.archivePeekID) { _, id in
            Reduce { state, _ in
                let closing = state.archiveBrowser
                state.archiveBrowser = id == nil
                    ? nil
                    : state.previewItem.map {
                        ArchiveBrowserFeature.State(archive: $0, serverURL: state.serverURL)
                    }
                return closing.map { ArchiveBrowserFeature.release($0.source) } ?? .none
            }
        }
        // An inspector open on an item that left this folder (deleted, moved away, gone in a
        // refresh) closes, rather than offering actions on a path that no longer exists.
        .onChange(of: \.items) { old, items in
            Reduce { state, _ in
                state.selectedItemIDs.formIntersection(items.ids)
                if state.isInfoShowingSelection {
                    return settleSelectionInfo(&state)
                }
                guard let shown = state.infoItem else { return .none }
                if shown.id == state.directoryPath {
                    guard old.count != items.count, let folder = state.folderItem(now: date.now) else { return .none }
                    return loadInfo(&state, item: folder, settle: Constants.inspectorFollowDelay)
                }
                guard items[id: shown.id] == nil else { return .none }
                return closeInfo(&state)
            }
        }
        .onChange(of: \.selectedItemIDs) { _, _ in
            Reduce { state, _ in
                settleSelectionInfo(&state)
            }
        }
    }
}

/// An item that sorts folders first then by name: `FileItem` and `SearchResultItem`.
protocol DirectoryFirstSortable {
    var name: String { get }
    var isDirectory: Bool { get }
}

extension FileItem: DirectoryFirstSortable {}
extension SearchResultItem: DirectoryFirstSortable {}

extension BrowseFeature {
    func openUploadReview(
        _ source: UploadReviewFeature.PickSource,
        startingAt folder: String? = nil,
        state: inout State
    ) -> Effect<Action> {
        state.uploadReview = UploadReviewFeature.State(
            serverURL: state.serverURL,
            startingDestination: folder.flatMap { $0.isEmpty ? nil : $0 } ?? state.directoryPath
        )
        return .send(.uploadReview(.presented(.stage(source))))
    }

    /// Stages the files and uploads them to `destination` straight away, no review sheet.
    func stageDirectUpload(_ urls: [URL], destination: String) -> Effect<Action> {
        let uploadStaging = uploadStaging
        return .run { send in
            var staged: [PickedFile] = []
            for await file in uploadStaging.stageDocuments(urls) {
                staged.append(file)
            }
            await send(.directUploadStaged(staged, destination: destination, requested: urls.count))
        }
    }
}
