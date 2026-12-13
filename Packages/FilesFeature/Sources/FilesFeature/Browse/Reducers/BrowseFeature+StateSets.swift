import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSettings
import FilesSupport
import Foundation
import NXTFoundation

public extension BrowseFeature.State {
    struct ServerCapabilities: OptionSet, Equatable, Sendable {
        public let rawValue: Int

        public init(rawValue: Int) {
            self.rawValue = rawValue
        }

        /// Personal folders are on (`features.personal.enabled`). Only the root screen asks, since
        /// the root volume listing never includes the account's own folder.
        public static let personalSpace = Self(rawValue: 1 << 0)
        /// A trash (any server since mid September 2026): the root offers a Trash row.
        public static let trash = Self(rawValue: 1 << 1)
        public static let userVolumes = Self(rawValue: 1 << 2)
        public static let versions = Self(rawValue: 1 << 3)
    }

    struct ListingFacts: OptionSet, Equatable, Sendable {
        public let rawValue: Int

        public init(rawValue: Int) {
            self.rawValue = rawValue
        }

        /// A favorites answer has landed. Until then `favoritePaths` says nothing, and toggling a star
        /// would re add a folder that is already a favorite, resetting its label, icon and color.
        public static let favoritesLoaded = Self(rawValue: 1 << 0)
        /// The items on screen are the cache first paint of a load that has not answered yet, not
        /// something a live load confirmed: a real server error must not keep them (rule #11). Not
        /// derivable from `phase` and `dataSource`: a refresh over live items is also `.loading` and
        /// `.live`, and only this tells those items apart from an unconfirmed saved copy.
        public static let cachePaint = Self(rawValue: 1 << 1)
        /// Pushed from the Offline tab: the screen offers only what works on files kept on the device
        /// (copy, share, save, remove from offline), so its access is narrowed when it lands.
        public static let keptOffline = Self(rawValue: 1 << 2)
    }

    enum NameSheet: Equatable, Sendable {
        case newFolder
        case newFile
    }

    struct InFlightWork: OptionSet, Equatable, Sendable {
        public let rawValue: Int

        public init(rawValue: Int) {
            self.rawValue = rawValue
        }

        public static let fileAction = Self(rawValue: 1 << 0)
        public static let bulkAction = Self(rawValue: 1 << 1)
    }

    struct PreviewTraits: OptionSet, Equatable, Sendable {
        public let rawValue: Int

        public init(rawValue: Int) {
            self.rawValue = rawValue
        }

        /// The open file came from a search hit, not this folder's listing: it can live in another
        /// folder or be hidden here, so its gallery holds it alone.
        public static let outsideListing = Self(rawValue: 1 << 0)
        /// The gallery handed a text file to the editor (its Edit button): the cover shows the editor
        /// for `previewItem` until it closes back to the gallery.
        public static let editing = Self(rawValue: 1 << 1)
    }

    var isPersonalSpaceEnabled: Bool {
        get { serverFeatures.contains(.personalSpace) }
        set { serverFeatures.set(.personalSpace, to: newValue) }
    }

    var isTrashAvailable: Bool {
        get { serverFeatures.contains(.trash) }
        set { serverFeatures.set(.trash, to: newValue) }
    }

    var isUserVolumesEnabled: Bool {
        get { serverFeatures.contains(.userVolumes) }
        set { serverFeatures.set(.userVolumes, to: newValue) }
    }

    internal var isVersionsEnabled: Bool {
        get { serverFeatures.contains(.versions) }
        set { serverFeatures.set(.versions, to: newValue) }
    }

    var hasLoadedFavorites: Bool {
        get { listingFacts.contains(.favoritesLoaded) }
        set { listingFacts.set(.favoritesLoaded, to: newValue) }
    }

    var isShowingCachePaint: Bool {
        get { listingFacts.contains(.cachePaint) }
        set { listingFacts.set(.cachePaint, to: newValue) }
    }

    var isKeptOffline: Bool {
        get { listingFacts.contains(.keptOffline) }
        set { listingFacts.set(.keptOffline, to: newValue) }
    }

    var isNewFolderSheetPresented: Bool {
        newItem.nameSheet == .newFolder
    }

    var isNewFileSheetPresented: Bool {
        newItem.nameSheet == .newFile
    }

    var transferProgress: Double? {
        transfer.phase.progress
    }

    var pendingTransferRetry: BrowseFeature.TransferRetry? {
        transfer.phase.retry
    }

    var transferConflict: BrowseFeature.TransferConflict? {
        transfer.phase.conflict
    }

    var isPerformingFileAction: Bool {
        get { inFlight.contains(.fileAction) }
        set { inFlight.set(.fileAction, to: newValue) }
    }

    var createWork: InFlightWork {
        newItem.isCreating ? .fileAction : []
    }

    var transferWork: InFlightWork {
        transfer.phase.isRunning ? .fileAction : []
    }

    var archivePasswordPrompt: BrowseFeature.ArchivePasswordPrompt? {
        archive.archivePasswordPrompt
    }

    var fileActionProgressMessage: String? {
        archive.fileActionProgressMessage
    }

    var bulkDeleteProgress: Double? {
        delete.bulkDeleteProgress
    }

    var infoItem: FileItem? {
        inspector.infoItem
    }

    var infoMetadata: FileMetadata? {
        inspector.infoMetadata
    }

    var infoUsage: StorageUsage? {
        inspector.infoUsage
    }

    var infoPhase: DataPhase {
        inspector.infoPhase
    }

    internal var infoPermissions: FilePermissions? {
        inspector.infoPermissions
    }

    internal var sharedLinks: [Share]? {
        inspector.sharedLinks
    }

    var infoSource: BrowseFeature.InfoSource {
        inspector.infoSource
    }

    var previewItem: FileItem? {
        preview.previewItem
    }

    internal var previewTraits: PreviewTraits {
        preview.previewTraits
    }

    var previewFileURL: URL? {
        preview.previewFileURL
    }

    var previewPhase: DataPhase {
        preview.previewPhase
    }

    var textContent: String? {
        preview.textContent
    }

    var textPhase: DataPhase {
        preview.textPhase
    }

    internal var savingTexts: [String: String] {
        preview.savingTexts
    }

    internal var textSaveConflict: TextSaveConflict? {
        preview.textSaveConflict
    }

    var textSaveError: String? {
        preview.textSaveError
    }

    internal var textPreview: TextPreviewState {
        preview.textPreview
    }

    internal var gallery: GalleryChrome {
        preview.gallery
    }

    var newlyCreatedFileID: FileItem.ID? {
        preview.newlyCreatedFileID
    }

    var searchQuery: String {
        search.searchQuery
    }

    var searchScope: BrowseFeature.SearchScope {
        search.searchScope
    }

    var elsewherePhase: DataPhase {
        search.elsewherePhase
    }

    var elsewhereResults: [SearchResultItem] {
        search.elsewhereResults
    }

    internal var volumeSearch: BrowseFeature.VolumeSearch {
        search.volumeSearch
    }

    var searchResults: IdentifiedArrayOf<SearchResultItem>? {
        search.searchResults
    }

    var searchPhase: DataPhase {
        search.searchPhase
    }

    var searchAnsweredTerm: String? {
        search.searchAnsweredTerm
    }

    var searchSavedItems: [String: FileItem]? {
        search.searchSavedItems
    }

    var searchOnDeviceIDs: Set<String> {
        search.searchOnDeviceIDs
    }

    var selectedSearchCategories: Set<FileCategory> {
        search.selectedSearchCategories
    }

    var searchLimit: Int {
        search.searchLimit
    }

    var searchShortfall: SearchShortfall? {
        search.searchShortfall
    }

    internal var searchInputs: BrowseSearchFeature.Inputs {
        BrowseSearchFeature.Inputs(
            items: items,
            favoritePaths: favoritePaths,
            shouldShowHiddenFiles: preferences.shouldShowHiddenFiles
        )
    }

    internal var hasSearchState: Bool {
        searchResults != nil || !elsewhereResults.isEmpty || !searchOnDeviceIDs.isEmpty
    }

    var folderSizeMode: FolderSizeMode {
        folderSizing.folderSizeMode
    }

    var folderSizes: [FileItem.ID: Int64] {
        folderSizing.folderSizes
    }

    var excludedFolderSizeIDs: Set<FileItem.ID> {
        folderSizing.excludedFolderSizeIDs
    }

    var refusedFolderSizeRefreshIDs: Set<FileItem.ID> {
        folderSizing.refusedFolderSizeRefreshIDs
    }

    internal var refreshingFolderSizeIDs: Set<FileItem.ID> {
        folderSizing.refreshingFolderSizeIDs
    }

    internal var folderSizeListing: BrowseFolderSizesFeature.Listing {
        BrowseFolderSizesFeature.Listing(folderIDs: items.filter(\.isDirectory).map(\.id), isLoaded: phase == .loaded)
    }

    var offlineItemIDs: Set<String> {
        offline.offlineItemIDs
    }

    var offlinePinnedItemIDs: Set<String> {
        offline.offlinePinnedItemIDs
    }

    internal var offlineRemoval: OfflineRemovalRequest? {
        offline.offlineRemoval
    }

    internal var offlineHitOutsideListing: FileItem.ID? {
        guard isPreviewOutsideListing, let id = previewItem?.id, items[id: id] == nil else { return nil }
        return id
    }

    var keptDeletes: [BrowseFeature.KeptDelete] {
        delete.keptDeletes
    }

    var isBulkActionInFlight: Bool {
        get { inFlight.contains(.bulkAction) }
        set { inFlight.set(.bulkAction, to: newValue) }
    }

    internal var isPreviewOutsideListing: Bool {
        previewTraits.contains(.outsideListing)
    }

    var isPreviewEditing: Bool {
        previewTraits.contains(.editing)
    }
}
