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

public extension BrowseFeature.State {
    internal var infoSharedLinks: [Share]? {
        guard let infoItem, ReceivedShareSpace.shareRoot(of: infoItem.id) == nil else { return nil }
        return FileInfoLoad.links(sharedLinks, at: infoItem.id)
    }

    internal var shareSheetNow: Date {
        @Dependency(\.date) var date
        return date.now
    }

    internal var infoSheetPhase: BrowseInfoSheetPhase? {
        guard let item = infoItem else { return nil }
        return infoMetadata != nil || infoErrorMessage != nil ? .result(item) : .loading(item)
    }

    #if os(macOS)
        internal func keptCopy(of item: FileItem) -> @Sendable () -> URL? {
            @Dependency(\.offlineFileStore) var offlineFileStore
            return offlineFileStore.pinned(to: cacheScope).keptCopy(of: item)
        }
    #endif

    internal var selectedOfflineAction: OfflineBulkAction? {
        OfflineBulkAction.resolve(
            selectedIDs: selectedItems.map(\.id),
            offlineIDs: offlineItemIDs
        )
    }

    func offersFolderSizeRefresh(_ item: FileItem) -> Bool {
        item.isDirectory && folderSizeMode != .off
            && !excludedFolderSizeIDs.contains(item.id) && !refusedFolderSizeRefreshIDs.contains(item.id)
    }

    var isShowingElsewhereResults: Bool {
        elsewherePhase == .loaded && !elsewhereResults.isEmpty
    }

    internal func searchHit(id: String) -> SearchResultItem? {
        searchResults?[id: id]
            ?? elsewhereResults.first { $0.id == id }
            ?? volumeSearch.results.first { $0.id == id }
    }

    var isSearchingMyFilesAndVolumes: Bool {
        effectiveSearchScope == .everywhere
            && directoryPath.split(separator: "/").first.map(String.init) == PersonalSpace.rootPath
    }

    internal var folderDepth: Int {
        directoryPath.split(separator: "/").count
    }

    var canWidenSearch: Bool {
        folderDepth > 0 && searchScope == .thisFolder
    }

    var effectiveSearchScope: BrowseFeature.SearchScope {
        folderDepth == 0 ? .everywhere : searchScope
    }

    internal var searchBasePath: String {
        if isSearchingMyFilesAndVolumes {
            return PersonalSpace.rootPath
        }
        return effectiveSearchScope == .everywhere ? "" : directoryPath
    }

    var sortOption: BrowseFeature.SortOption {
        savedSort?.option ?? defaultSortOption
    }

    var sortDirection: BrowseFeature.SortDirection {
        savedSort?.direction ?? defaultSortDirection
    }

    internal var savedSort: (option: BrowseFeature.SortOption, direction: BrowseFeature.SortDirection)? {
        guard let sort = rootSort ?? preferences.folderSort(for: directoryPath),
              let option = BrowseFeature.SortOption(rawValue: sort.field)
        else { return nil }
        return (option, sort.isAscending ? .ascending : .descending)
    }

    var isInfoShowingSelection: Bool {
        infoSource == .selection
    }

    var isInfoFromPreview: Bool {
        infoSource == .preview
    }

    var isInspectorOpen: Bool {
        infoItem != nil || isInfoShowingSelection || isInfoAwaitingResult
    }

    var isInfoAwaitingResult: Bool {
        infoSource == .search(nil)
    }

    var inspectedSearchResult: SearchResultItem? {
        guard case let .search(result) = infoSource else { return nil }
        return result
    }

    internal var isInfoFromSearch: Bool {
        guard case .search = infoSource else { return false }
        return true
    }

    var infoErrorMessage: String? {
        infoPhase.errorMessage
    }

    internal var shouldShowDeviceContent: Bool {
        isKeptOffline || dataSource != .live
    }

    var previewErrorMessage: String? {
        previewPhase.errorMessage
    }

    var isSavingTextContent: Bool {
        previewItem.map { savingTexts[$0.id] != nil } ?? false
    }

    var isTextSaveConflictPresented: Bool {
        textSaveConflict?.phase == .asking
    }

    internal struct TextSaveConflict: Equatable, Sendable {
        enum Phase: Equatable, Sendable {
            case asking
            case dismissed
        }

        var pendingText: String
        var phase = Phase.asking
    }

    var isLoadingTextContent: Bool {
        textPhase == .loading
    }

    var textEditorErrorMessage: String? {
        textPhase.errorMessage ?? textSaveError
    }

    internal var textLoad: TextLoadState {
        if let message = textEditorErrorMessage {
            return .failed(message)
        }
        if isLoadingTextContent {
            return .loading
        }
        return isSavingTextContent ? .saving : .idle
    }

    var isSearching: Bool {
        !SearchTerm(searchQuery).isEmpty
    }

    var isSearchPending: Bool {
        isSearching && searchPhase == .loading
    }

    var isSearchOffline: Bool {
        searchPhase == .failed(FilesClientError.offline.userMessage)
    }

    internal var mayAnswerFromSavedListings: Bool {
        SearchTerm(searchQuery).isTooShort || isSearchOffline
    }

    internal var isShowingSearchAnswer: Bool {
        searchAnsweredTerm != nil && searchResults?.isEmpty == false
    }

    var searchFailureMessage: String? {
        isSearching ? searchPhase.errorMessage : nil
    }

    var isSearchTermTooShort: Bool {
        SearchTerm(searchQuery).isTooShort
    }

    var canShowMoreSearchResults: Bool {
        guard case .firstOnly = searchShortfall else { return false }
        return searchLimit < (FilesClient.searchLimitSteps.last ?? searchLimit)
    }

    var displayedItems: IdentifiedArrayOf<FileItem> {
        IdentifiedArrayOf.firstWins(BrowseFeature.sorted(
            filteredItems,
            by: sortOption,
            direction: sortDirection,
            folderSizes: folderSizes
        ))
    }

    internal var visibleItems: [FileItem] {
        preferences.shouldShowHiddenFiles ? items.elements : items.elements.filter { !isHiddenFileName($0.name) }
    }

    internal var filteredItems: [FileItem] {
        let active = activeFolderCategories
        guard !active.isEmpty else { return visibleItems }
        return visibleItems.filter { active.contains(Self.category(of: $0)) }
    }

    internal var activeFolderCategories: Set<FileCategory> {
        guard !selectedFolderCategories.isEmpty else { return [] }
        return selectedFolderCategories.intersection(availableFolderCategories)
    }

    var availableFolderCategories: [FileCategory] {
        let present = Set(visibleItems.map(Self.category(of:)))
        guard present.count > 1 else { return [] }
        return FileCategory.allCases.filter(present.contains)
    }

    internal static func category(of item: FileItem) -> FileCategory {
        FileCategory.of(kind: item.kind, isDirectory: item.isDirectory)
    }

    internal var isAllSelected: Bool {
        hasDisplayedItems && selectedItems.count == displayedItemCount
    }

    var hasDisplayedItems: Bool {
        guard selectedFolderCategories.isEmpty else { return !filteredItems.isEmpty }
        return preferences.shouldShowHiddenFiles ? !items.isEmpty : items.contains { !isHiddenFileName($0.name) }
    }

    var displayedItemCount: Int {
        guard selectedFolderCategories.isEmpty else { return filteredItems.count }
        return preferences.shouldShowHiddenFiles
            ? items.count
            : items.reduce(0) { isHiddenFileName($1.name) ? $0 : $0 + 1 }
    }

    var displayedSearchResults: IdentifiedArrayOf<SearchResultItem>? {
        guard let searchResults else { return nil }
        let visible = preferences.shouldShowHiddenFiles
            ? searchResults
            : searchResults.filter { !isHiddenFileName($0.name) }
        guard !selectedSearchCategories.isEmpty else { return visible }
        return visible.filter { selectedSearchCategories.contains(Self.category(of: $0)) }
    }

    var searchResultSections: SearchResultSections {
        SearchResultSections(displayedSearchResults.map(Array.init) ?? [], onDeviceIDs: searchOnDeviceIDs)
    }

    internal var displayedVolumeResults: [SearchResultItem] {
        let visible = visibleVolumeResults
        guard !selectedSearchCategories.isEmpty else { return visible }
        return visible.filter { selectedSearchCategories.contains(Self.category(of: $0)) }
    }

    internal var volumeResultSections: SearchResultSections {
        SearchResultSections(displayedVolumeResults, onDeviceIDs: searchOnDeviceIDs)
    }

    var isEverySearchLaneEmpty: Bool {
        (displayedSearchResults?.isEmpty ?? true) && displayedVolumeResults.isEmpty
    }

    var isAnySearchLanePending: Bool {
        isSearchPending || (isSearching && volumeSearch.phase == .loading)
    }

    internal var visibleVolumeResults: [SearchResultItem] {
        preferences.shouldShowHiddenFiles
            ? volumeSearch.results
            : volumeSearch.results.filter { !isHiddenFileName($0.name) }
    }

    var availableSearchCategories: [FileCategory] {
        FileCategory.present(in: visibleSearchResults + visibleVolumeResults)
    }

    var searchCategoryCounts: [FileCategory: Int] {
        FileCategory.counts(in: visibleSearchResults + visibleVolumeResults)
    }

    internal var visibleSearchResults: [SearchResultItem] {
        guard let searchResults else { return [] }
        return preferences.shouldShowHiddenFiles
            ? searchResults.elements
            : searchResults.filter { !isHiddenFileName($0.name) }.elements
    }

    internal static func category(of result: SearchResultItem) -> FileCategory {
        FileCategory.of(kind: (result.name as NSString).pathExtension, isDirectory: result.isDirectory)
    }
}
