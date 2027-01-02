import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesArchive
import FilesClient
import FilesPermissions
import FilesPreview
import FilesShareLinks
import FilesSupport
import FolderPickerFeature
import Foundation
import NetworkClient
import ShareUploads
import SwiftUI

public extension BrowseFeature {
    @ObservableState
    struct State: Equatable, Sendable {
        var serverURL: URL
        let cacheScope: String
        var directoryPath: String
        var title: String
        public var items: IdentifiedArrayOf<FileItem> = []
        var reveal: BrowseReveal?
        var scrollTargetID: FileItem.ID?
        var highlightedItemID: FileItem.ID?
        var favoritePaths: Set<String> = []
        var togglingFavoritePaths: Set<String> = []
        var listingFacts: ListingFacts = []
        var offline: BrowseOfflineFeature.State
        var keptShare: KeptFilesShare?

        var serverFeatures: ServerCapabilities = []
        #if os(iOS)
            var versionsItem: FileItem?
            var infoSheetVersions = VersionsFeature.State()
        #endif
        var inspectorVersions = VersionsFeature.State()
        @Shared(.inMemory(AccountRole.isAdminSharedKey)) var isAdmin = false
        var archiveExtensions: [String] = []
        var featuresNeedingNewerServer: [ServerFeatureRequirement] = []
        var officeExtensions: [String] = []
        var folderSizing: BrowseFolderSizesFeature.State
        var access: FileAccess?
        var shareName: String?
        var shareTarget: FileItem?
        var presented: BrowsePresentation?
        var toast = BrowseToastSlot()
        var padToast = BrowseToastSlot()
        var phase: DataPhase = .idle
        var failureDetails = FailureDetails.hidden
        var listingFailure: ListingFailure?
        var refreshFailure: RefreshFailure?
        var dataSource: CachedListSource = .live
        var createdFolderIDs: Set<FileItem.ID> = []
        var search: BrowseSearchFeature.State
        var selectedFolderCategories: Set<FileCategory> = []
        var rootSort: FolderSort?
        @Shared(.appStorage(AppStorageKeys.defaultSortOption)) var defaultSortOption = SortOption.name
        @Shared(.appStorage(AppStorageKeys.defaultSortDirection)) var defaultSortDirection = SortDirection.ascending
        @Shared(.appStorage(AppStorageKeys.openOfficeInEditor)) var shouldOpenOfficeInEditor = true

        @Shared(.inMemory(UserPreferences.sharedKey)) var preferences = UserPreferences()
        @Shared(.inMemory(FileClipboard.sharedKey)) var clipboard: FileClipboard?
        @Shared(.inMemory(FileUndoEntry.sharedKey)) var undoStack: [FileUndoEntry] = []
        @Shared(.inMemory(FileUndoEntry.redoSharedKey)) var redoStack: [FileUndoEntry] = []
        @Shared(.inMemory(DownloadAccountScope.sharedKey)) var downloadScope = ""
        @Shared(.inMemory(AccountSummary.sharedKey)) var accounts: [AccountSummary] = []
        public var uploads: BrowseUploadsFeature.State
        @Presents var permissions: PermissionsFeature.State?
        @Presents var officeEditor: OfficeEditorFeature.State?
        @Presents var archiveBrowser: ArchiveBrowserFeature.State?
        var transfer: BrowseTransferFeature.State
        var awaitedArrivalIDs: Set<FileItem.ID> = []
        var arrivalChecksLeft = 0
        var clipboardStagedMessage: String?
        @Shared(.inMemory(LaunchFolder.sharedKey)) var launchFolder: String?
        var renameSheetItem: FileItem?
        var newItem: BrowseNewItemFeature.State
        var inFlight: InFlightWork = []
        var fileActionErrorMessage: String?
        var isSelecting = false
        var selectedItemIDs: Set<FileItem.ID> = []
        var delete: BrowseDeleteFeature.State
        var archive: BrowseArchiveFeature.State
        var bulkDownloadChoice: [FileItem]?
        var trashNotice: MovedToTrashNotice?
        var downloadSuccessMessage: String?
        var inspector: ItemInspectorFeature.State
        @Shared(.inMemory(ShareLinksRevision.key)) var shareLinksRevision = 0

        var preview: BrowsePreviewFeature.State

        init(serverURL: URL, directoryPath: String, title: String) {
            self.serverURL = serverURL
            self.directoryPath = directoryPath
            self.title = title
            newItem = BrowseNewItemFeature.State(serverURL: serverURL, directoryPath: directoryPath)
            transfer = BrowseTransferFeature.State(serverURL: serverURL, directoryPath: directoryPath)
            delete = BrowseDeleteFeature.State(serverURL: serverURL, directoryPath: directoryPath)
            archive = BrowseArchiveFeature.State(serverURL: serverURL)
            @Dependency(\.cacheScope) var cacheScopeSource
            cacheScope = cacheScopeSource.current()
            offline = BrowseOfflineFeature.State(cacheScope: cacheScope, directoryPath: directoryPath)
            uploads = BrowseUploadsFeature.State(serverURL: serverURL, directoryPath: directoryPath)
            search = .init(serverURL: serverURL, cacheScope: cacheScope, directoryPath: directoryPath)
            preview = BrowsePreviewFeature.State(serverURL: serverURL, directoryPath: directoryPath)
            inspector = ItemInspectorFeature.State(serverURL: serverURL, screen: .folder(directoryPath))
            folderSizing = BrowseFolderSizesFeature.State(
                serverURL: serverURL, cacheScope: cacheScope, directoryPath: directoryPath
            )
            @Dependency(\.jsonCacheStore) var jsonCacheStore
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
