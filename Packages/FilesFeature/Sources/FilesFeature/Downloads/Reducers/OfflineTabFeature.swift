import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Foundation
import Localization
import SwiftUI

/// The Offline tab: the pinned items, plus the files `LegacyDownloadStore` holds from earlier versions.
/// Deleting a saved file here only changes this device: it never touches
/// the server, unlike every other delete action in the app (`BrowseFeature`'s `deleteTapped`).
@Reducer
public struct OfflineTabFeature {
    public enum SortOption: String, Hashable, Sendable, CaseIterable {
        case name, size, dateAdded

        var title: String {
            switch self {
            case .name: L10n.Sort.name
            case .size: L10n.Sort.size
            case .dateAdded: L10n.Sort.dateAdded
            }
        }

        var icon: Image {
            switch self {
            case .name: IconKit.textformat
            case .size: IconKit.size
            case .dateAdded: IconKit.calendar
            }
        }
    }

    @ObservableState
    public struct State: Equatable {
        public var downloads: IdentifiedArrayOf<LocalDownload> = []
        /// The load lifecycle: `.idle` → `.loaded` / `.failed` (the initial scan is local and
        /// synchronous, so `.loading` only ever shows during an explicit refresh).
        public var phase: DataPhase = .idle
        /// A failed delete, or a refresh failure over an already populated list, surfaced as a
        /// toast rather than the full screen `phase.errorMessage`.
        public var actionErrorMessage: String?

        /// The first load's failure text, if it's still the current state.
        public var errorMessage: String? {
            phase.errorMessage
        }

        public var deleteConfirmationItem: LocalDownload?
        public var renameItem: LocalDownload?
        public var searchQuery = ""
        public var sortOption: SortOption = .name
        public var sortDirection: BrowseFeature.SortDirection = .ascending
        public var isSelecting = false
        public var selectedDownloadIDs: Set<LocalDownload.ID> = []
        /// Pinned items picked in select mode; they can only be removed from offline, never deleted.
        public var selectedPinnedPaths: Set<String> = []
        public var tableSelection: Set<String> = []
        public var bulkDeletePhase: ConfirmPhase = .idle
        /// Current account's downloads scope, so the tab lists only this account's files.
        @Shared(.inMemory(DownloadAccountScope.sharedKey)) public var downloadScope = ""
        /// The Thumbnails setting, so pinned files draw theirs like Browse does.
        @Shared(.inMemory(UserPreferences.sharedKey)) public var preferences = UserPreferences()

        /// Where pinned folders open: the tab browses them like Browse does. Nil only in tests and
        /// previews that never open one.
        public var serverURL: URL?
        public var path = StackState<BrowseFeature.State>()
        public var forwardStack: [BrowseFeature.State] = []
        /// A pinned file opened on its own, in a cover over the tab.
        @Presents public var previewHost: BrowseFeature.State?
        /// The account the tab belongs to, so a pinned file opens from its own kept copy.
        let cacheScope: String

        public init(serverURL: URL? = nil) {
            self.serverURL = serverURL
            @Dependency(\.cacheScope) var cacheScopeSource
            cacheScope = cacheScopeSource.current()
        }
    }

    public enum Action: Equatable, Sendable {
        case onAppear
        case refreshButtonTapped
        case downloadsResponse(Result<[LocalDownload], FilesClientError>)
        case deleteTapped(LocalDownload)
        case deleteCancelled
        case deleteConfirmed
        case deleteResponse(Result<String, FilesClientError>)
        case renameTapped(LocalDownload)
        case renameCancelled
        case renameConfirmed(String)
        case renameResponse(Result<[LocalDownload], FilesClientError>)
        case searchQueryChanged(String)
        case sortOptionChanged(SortOption)
        case sortDirectionChanged(BrowseFeature.SortDirection)
        case selectModeToggled
        case preferenceToggled(UserPreferenceKey, Bool)
        case tableSelectionChanged(Set<String>)
        case itemSelectionToggled(LocalDownload.ID)
        case pinnedSelectionToggled(path: String)
        /// A finger slide across the tab in select mode picked these pinned items and saved files.
        case selectionSwept(pinnedPaths: Set<String>, downloadIDs: Set<LocalDownload.ID>)
        /// `pinnedPaths` is what the tab shows of the pinned items, searched and sorted like the rest.
        case selectAllTapped(pinnedPaths: [String])
        /// The selected pinned items were removed from offline: select mode ends like after a delete.
        case pinnedSelectionRemoved
        /// The pinned items on screen changed (a run finished, an unpin elsewhere, the search): a picked
        /// item no longer shown leaves the selection, so the count and Select All match what is listed.
        case shownPinnedPathsChanged([String])
        case deselectAllTapped
        case bulkDeleteTapped
        case bulkDeleteCancelled
        case bulkDeleteConfirmed
        case bulkDeleteResponse([LocalDownload.ID])
        /// A pinned row or tile was tapped: a folder opens in place, a file in a preview.
        case pinnedItemTapped(OfflinePinnedRoot)
        /// A pinned folder row was tapped.
        case openFolderTapped(path: String)
        /// A pinned file row was tapped: it opens from its kept copy, with or without a connection.
        case pinnedFileTapped(path: String)
        case previewHost(PresentationAction<BrowseFeature.Action>)
        /// The pinned file's preview asked to see its share links.
        case viewSharesFromPreviewTapped
        /// Pins changed: pushed folders recompute which of their items are offline.
        case offlineAvailabilityChanged
        case path(StackActionOf<BrowseFeature>)
        case goBack
        case goForward
        case delegate(Delegate)

        /// What a folder opened from this tab asks of the rest of the app, as from Browse.
        public enum Delegate: Equatable, Sendable {
            /// "Open Trash" on the toast after a delete in a folder opened here.
            case openTrashTapped
            case offlinePinRequested([FileItem])
            case offlineUnpinRequested(path: String)
            case uploadRequested([PendingUpload])
            case downloadRequested([FileItem])
            case saveRequested([DownloadSaveRequest])
            case favoritesChanged
            case goToSharedTab
        }
    }

    @Dependency(\.localDownloadStore) var localDownloadStore
    @Dependency(\.offlineFileStore) var offlineFileStore
    @Dependency(\.date) var date

    enum CancelID { case load }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce(reduceOfflineTab)
            .forEach(\.path, action: \.path) {
                BrowseFeature()
            }
            .ifLet(\.$previewHost, action: \.previewHost) {
                BrowseFeature()
            }
    }
}
