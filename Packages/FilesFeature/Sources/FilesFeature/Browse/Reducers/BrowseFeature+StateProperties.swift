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

public extension BrowseFeature {
    @ObservableState
    struct State: Equatable, Sendable {
        public var serverURL: URL
        let cacheScope: String
        public var directoryPath: String
        public var title: String
        public var items: IdentifiedArrayOf<FileItem> = []
        var reveal: BrowseReveal?
        var scrollTargetID: FileItem.ID?
        public var favoritePaths: Set<String> = []
        public var listingFacts: ListingFacts = []
        public var offlineItemIDs: Set<String> = []
        public var offlinePinnedItemIDs: Set<String> = []
        var offlineRemoval: OfflineRemovalRequest?
        var keptShare: KeptFilesShare?

        public var serverFeatures: ServerCapabilities = []
        #if os(iOS)
            var versionsItem: FileItem?
            var infoSheetVersions = VersionsFeature.State()
        #endif
        var inspectorVersions = VersionsFeature.State()
        @Shared(.inMemory(AccountRole.isAdminSharedKey)) public var isAdmin = false
        var archiveExtensions: [String] = []
        var officeExtensions: [String] = []
        public var folderSizeMode: FolderSizeMode = .off
        public var folderSizes: [FileItem.ID: Int64] = [:]
        public var excludedFolderSizeIDs: Set<FileItem.ID> = []
        public var refusedFolderSizeRefreshIDs: Set<FileItem.ID> = []

        var refreshingFolderSizeIDs: Set<FileItem.ID> = []
        public var access: FileAccess?
        public var shareName: String?
        public var shareTarget: FileItem?
        var presented: BrowsePresentation?
        var toast = BrowseToastSlot()
        var padToast = BrowseToastSlot()
        public var phase: DataPhase = .idle
        var listingFailure: ListingFailure?
        public var dataSource: DataSource = .live
        public var createdFolderIDs: Set<FileItem.ID> = []
        public var searchQuery = ""
        public var searchScope: SearchScope = .thisFolder
        public var elsewherePhase: DataPhase = .idle
        public var elsewhereResults: [SearchResultItem] = []

        var volumeSearch = VolumeSearch()

        public var searchResults: IdentifiedArrayOf<SearchResultItem>?
        public var searchPhase: DataPhase = .idle
        public var searchAnsweredTerm: String?
        public var searchSavedItems: [String: FileItem]?
        public var searchOnDeviceIDs: Set<String> = []
        public var selectedSearchCategories: Set<FileCategory> = []
        public var selectedFolderCategories: Set<FileCategory> = []
        public var searchLimit = FilesClient.searchLimitSteps[0]
        public var searchShortfall: SearchShortfall?
        var rootSort: FolderSort?
        @Shared(.appStorage(AppStorageKeys.defaultSortOption)) var defaultSortOption = SortOption.name
        @Shared(.appStorage(AppStorageKeys.defaultSortDirection)) var defaultSortDirection = SortDirection.ascending
        @Shared(.appStorage(AppStorageKeys.openOfficeInEditor)) var shouldOpenOfficeInEditor = true

        @Shared(.inMemory(UserPreferences.sharedKey)) public var preferences = UserPreferences()
        @Shared(.inMemory(FileClipboard.sharedKey)) public var clipboard: FileClipboard?
        @Shared(.inMemory(FileUndoEntry.sharedKey)) public var undoStack: [FileUndoEntry] = []
        @Shared(.inMemory(FileUndoEntry.redoSharedKey)) public var redoStack: [FileUndoEntry] = []
        @Shared(.inMemory(DownloadAccountScope.sharedKey)) public var downloadScope = ""
        @Presents public var destinationPicker: DestinationPickerFeature.State?
        @Presents public var uploadReview: UploadReviewFeature.State?
        @Presents public var permissions: PermissionsFeature.State?
        @Presents public var officeEditor: OfficeEditorFeature.State?
        @Presents var archiveBrowser: ArchiveBrowserFeature.State?
        public var transferSuccessMessage: String?
        public var transferErrorMessage: String?
        public var pendingTransferRetry: TransferRetry?
        public var awaitedArrivalIDs: Set<FileItem.ID> = []
        public var arrivalChecksLeft = 0
        public var transferConflict: TransferConflict?
        public var clipboardStagedMessage: String?
        public var launchFolderNotice: String?
        @Shared(.inMemory(LaunchFolder.sharedKey)) public var launchFolder: String?
        public var renameSheetItem: FileItem?
        public var nameSheet: NameSheet?
        public var newFileServerExtensions: [String] = []
        public var newlyCreatedFileID: FileItem.ID?
        public var deleteConfirmationItem: FileItem?
        public var deleteImpactCheck: DeleteImpactCheck = .idle
        public var inFlight: InFlightWork = []
        public var fileActionErrorMessage: String?
        public var isSelecting = false
        public var selectedItemIDs: Set<FileItem.ID> = []
        public var bulkDeleteProgress: Double?
        public var transferProgress: Double?
        public var bulkDeletePhase: ConfirmPhase = .idle
        public var keptDeletes: [KeptDelete] = []
        public var archivePasswordPrompt: ArchivePasswordPrompt?
        public var bulkDownloadChoice: [FileItem]?
        public var trashNotice: MovedToTrashNotice?
        public var fileActionProgressMessage: String?
        public var downloadSuccessMessage: String?
        public var infoItem: FileItem?
        public var infoMetadata: FileMetadata?
        public var infoUsage: StorageUsage?
        public var infoPhase: DataPhase = .idle
        var infoPermissions: FilePermissions?
        var sharedLinks: [Share]?
        @Shared(.inMemory(SharedFeature.revisionKey)) var shareLinksRevision = 0
        public var infoSource = InfoSource.browse

        public var previewItem: FileItem?
        var previewTraits: PreviewTraits = []

        public var previewFileURL: URL?
        public var previewPhase: DataPhase = .idle

        public var textContent: String?
        public var textPhase: DataPhase = .idle
        var savingTexts: [String: String] = [:]

        var textSaveConflict: TextSaveConflict?

        public var textSaveError: String?
        var textPreview = TextPreviewState()
        var gallery = GalleryChrome()

        public init(serverURL: URL, directoryPath: String, title: String) {
            self.serverURL = serverURL
            self.directoryPath = directoryPath
            self.title = title
            @Dependency(\.cacheScope) var cacheScopeSource
            cacheScope = cacheScopeSource.current()
            @Dependency(\.jsonCacheStore) var jsonCacheStore
            folderSizeMode = ListCache.load(
                jsonCacheStore, BrowseFeature.folderSizeModeCacheNamespace, serverURL: serverURL, scope: cacheScope,
                as: FolderSizeMode.self
            )?.value ?? .off
            archiveExtensions = ListCache.load(
                jsonCacheStore, BrowseFeature.archiveExtensionsCacheNamespace, serverURL: serverURL, scope: cacheScope,
                as: [String].self
            )?.value ?? []
            officeExtensions = ListCache.load(
                jsonCacheStore, BrowseFeature.officeExtensionsCacheNamespace, serverURL: serverURL, scope: cacheScope,
                as: [String].self
            )?.value ?? []
            isVersionsEnabled = ListCache.load(
                jsonCacheStore, BrowseFeature.versionsCacheNamespace, serverURL: serverURL, scope: cacheScope,
                as: Bool.self
            )?.value ?? false
            if directoryPath.isEmpty {
                isPersonalSpaceEnabled = ListCache.load(
                    jsonCacheStore, BrowseFeature.personalSpaceCacheNamespace, serverURL: serverURL, scope: cacheScope,
                    as: Bool.self
                )?.value ?? false
                isUserVolumesEnabled = ListCache.load(
                    jsonCacheStore, BrowseFeature.userVolumesCacheNamespace, serverURL: serverURL, scope: cacheScope,
                    as: Bool.self
                )?.value ?? false
            }
        }
    }
}
