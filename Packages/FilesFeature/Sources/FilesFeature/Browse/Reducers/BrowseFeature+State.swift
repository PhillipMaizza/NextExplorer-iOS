import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesPreview
import FilesSettings
import FilesShareLinks
import FilesSupport
import Foundation
import NetworkClient
import ShareUploads
import SwiftUI

extension BrowseFeature.State {
    var infoSharedLinks: [Share]? {
        guard let infoItem, PersonalSpace.receivedShareRoot(of: infoItem.id) == nil else { return nil }
        return FileInfoLoad.links(sharedLinks, at: infoItem.id)
    }

    var shareSheetNow: Date {
        @Dependency(\.date) var date
        return date.now
    }

    var infoSheetPhase: BrowseInfoSheetPhase? {
        guard let item = infoItem else { return nil }
        return infoMetadata != nil || infoErrorMessage != nil ? .result(item) : .loading(item)
    }

    #if os(macOS)
        func keptCopy(of item: FileItem) -> @Sendable () -> URL? {
            @Dependency(\.offlineFileStore) var offlineFileStore
            return offlineFileStore.pinned(to: cacheScope).keptCopy(of: item)
        }
    #endif

    func offlineAction(for picked: [FileItem]) -> OfflineBulkAction? {
        OfflineBulkAction.resolve(selectedIDs: picked.map(\.id), offlineIDs: offlineItemIDs)
    }

    func offersFolderSizeRefresh(_ item: FileItem) -> Bool {
        item.isDirectory && folderSizeMode != .off
            && !excludedFolderSizeIDs.contains(item.id) && !refusedFolderSizeRefreshIDs.contains(item.id)
    }

    var isShowingElsewhereResults: Bool {
        elsewherePhase == .loaded && !elsewhereResults.isEmpty
    }

    func searchHit(id: String) -> SearchResultItem? {
        searchResults?[id: id]
            ?? elsewhereResults.first { $0.id == id }
            ?? volumeSearch.results.first { $0.id == id }
    }

    var isSearchingMyFilesAndVolumes: Bool {
        search.isSearchingMyFilesAndVolumes
    }

    var canWidenSearch: Bool {
        search.canWidenSearch
    }

    var effectiveSearchScope: BrowseFeature.SearchScope {
        search.effectiveSearchScope
    }

    var searchBasePath: String {
        search.searchBasePath
    }

    var sortOption: SortOption {
        savedSort?.option ?? defaultSortOption
    }

    var sortDirection: SortDirection {
        savedSort?.direction ?? defaultSortDirection
    }

    var savedSort: (option: SortOption, direction: SortDirection)? {
        guard let sort = rootSort ?? preferences.folderSort(for: directoryPath),
              let option = SortOption(rawValue: sort.field)
        else { return nil }
        return (option, sort.isAscending ? .ascending : .descending)
    }

    var isInfoShowingSelection: Bool {
        infoSource == .selection
    }

    var isInfoFromPreview: Bool {
        infoSource == .preview
    }

    var canShowInspector: Bool {
        !isInspectorOpen && (isSearching || !directoryPath.isEmpty)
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

    var isInfoFromSearch: Bool {
        guard case .search = infoSource else { return false }
        return true
    }

    var infoErrorMessage: String? {
        infoPhase.errorMessage
    }

    var shouldShowDeviceContent: Bool {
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

    var isLoadingTextContent: Bool {
        textPhase == .loading
    }

    var textLoad: TextLoadState {
        if let message = textPhase.errorMessage {
            return .failed(message)
        }
        if let message = textSaveError {
            return .saveFailed(message)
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
        search.isSearchOffline
    }

    var searchFailureMessage: String? {
        isSearching ? searchPhase.errorMessage : nil
    }

    var isTooShortHintOverResults: Bool {
        isSearching && isSearchTermTooShort && displayedSearchResults?.isEmpty == false
    }

    var isSearchTermTooShort: Bool {
        SearchTerm(searchQuery).isTooShort
    }

    var canShowMoreSearchResults: Bool {
        search.canShowMoreSearchResults
    }

    var displayedItems: IdentifiedArrayOf<FileItem> {
        IdentifiedArrayOf.firstWins(sorted(filteredItems))
    }

    func sorted(_ items: [FileItem]) -> [FileItem] {
        FileItem.sorted(items, by: sortOption, direction: sortDirection, folderSizes: folderSizes)
    }

    var visibleItems: [FileItem] {
        preferences.shouldShowHiddenFiles ? items.elements : items.elements.filter { !isHiddenFileName($0.name) }
    }

    var filteredItems: [FileItem] {
        let active = activeFolderCategories
        guard !active.isEmpty else { return visibleItems }
        return visibleItems.filter { active.contains(Self.category(of: $0)) }
    }

    var activeFolderCategories: Set<FileCategory> {
        guard !selectedFolderCategories.isEmpty else { return [] }
        return selectedFolderCategories.intersection(availableFolderCategories)
    }

    var hasSomethingToSearch: Bool {
        if isSearching || !items.isEmpty { return true }
        return phase.errorMessage == nil && !(isListingKnown && directoryPath.isEmpty)
    }

    var availableFolderCategories: [FileCategory] {
        let present = Set(visibleItems.map(Self.category(of:)))
        guard present.count > 1 else { return [] }
        return FileCategory.allCases.filter(present.contains)
    }

    var folderCategoryCounts: [FileCategory: Int] {
        FileCategory.counts(visibleItems.map(Self.category(of:)))
    }

    static func category(of item: FileItem) -> FileCategory {
        FileCategory.of(kind: item.kind, isDirectory: item.isDirectory)
    }

    var isAllSelected: Bool {
        guard !isSearching else {
            let hits = selectableHits.ids
            return !hits.isEmpty && selectedItemIDs.isSuperset(of: hits)
        }
        return !selectedItemIDs.isEmpty && hasDisplayedItems && unsortedPicks.count == displayedItemCount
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

    var displayedVolumeResults: [SearchResultItem] {
        let visible = visibleVolumeResults
        guard !selectedSearchCategories.isEmpty else { return visible }
        return visible.filter { selectedSearchCategories.contains(Self.category(of: $0)) }
    }

    var volumeResultSections: SearchResultSections {
        SearchResultSections(displayedVolumeResults, onDeviceIDs: searchOnDeviceIDs)
    }

    var isEverySearchLaneEmpty: Bool {
        (displayedSearchResults?.isEmpty ?? true) && displayedVolumeResults.isEmpty
    }

    var isAnySearchLanePending: Bool {
        isSearchPending || (isSearching && volumeSearch.phase == .loading)
    }

    var visibleVolumeResults: [SearchResultItem] {
        search.visibleVolumeResults(showingHidden: preferences.shouldShowHiddenFiles)
    }

    var availableSearchCategories: [FileCategory] {
        search.availableSearchCategories(showingHidden: preferences.shouldShowHiddenFiles)
    }

    var searchCategoryCounts: [FileCategory: Int] {
        guard !isAnySearchLanePending else { return [:] }
        return FileCategory.counts((visibleSearchResults + visibleVolumeResults).map(Self.category(of:)))
    }

    var visibleSearchResults: [SearchResultItem] {
        search.visibleSearchResults(showingHidden: preferences.shouldShowHiddenFiles)
    }

    static func category(of result: SearchResultItem) -> FileCategory {
        FileCategory.of(kind: (result.name as NSString).pathExtension, isDirectory: result.isDirectory)
    }
}
