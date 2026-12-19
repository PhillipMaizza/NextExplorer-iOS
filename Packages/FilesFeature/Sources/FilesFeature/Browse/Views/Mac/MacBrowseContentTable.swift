#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSupport
    import Foundation
    import Localization
    import SwiftUI

    /// Browse on the Mac: the sortable file table with the saved copy note under it (a table has
    /// no footer row), or while searching, the scope bar over a results table of its own.
    struct MacBrowseContentTable<FileActions: View>: View {
        let store: StoreOf<BrowseFeature>
        let shouldKeepClipboard: Bool
        @Binding var isFilesPickerPresented: Bool
        let onOpen: (FileItem) -> Void
        @Binding var isPeeking: Bool
        @ViewBuilder let fileActions: (FileItem) -> FileActions

        var body: some View {
            if store.isShowingElsewhereResults {
                MacElsewhereResults(
                    elsewhere: store.elsewhereResults,
                    searchQuery: store.searchQuery,
                    favoritePaths: store.favoritePaths,
                    serverURL: store.preferences.shouldShowThumbnails ? store.serverURL : nil,
                    shareNames: store.receivedShareNames,
                    onOpen: { store.send(.searchResultButtonTapped($0)) },
                    onShowEverywhere: { store.send(.search(.searchScopeChanged(.everywhere))) },
                    fileActions: hitActions
                )
                .transition(.opacity)
            } else if store.isSearching {
                searchContent
                    .transition(.opacity)
            } else {
                table
                    .transition(.opacity)
            }
        }

        private var searchContent: some View {
            VStack(spacing: 0) {
                MacSearchScopeBar(
                    availableCategories: store.availableSearchCategories,
                    counts: store.searchCategoryCounts,
                    selectedCategories: store.selectedSearchCategories,
                    onToggle: { store.send(.search(.searchCategoryToggled($0))) },
                    onShowAll: { store.send(.search(.searchFilterCleared)) }
                )
                if store.isSearchFailedBannerShown {
                    FailureBanner(title: L10n.EmptyGuide.searchFailedBanner, inset: PaneInset.sectionHeader) {
                        store.send(.search(.searchRetryButtonTapped))
                    }
                    .transition(.opacity)
                }
                MacSearchResultsTable(
                    sections: store.searchResultSections,
                    lanes: store.shownSearchLanes,
                    favoritePaths: store.favoritePaths,
                    serverURL: store.preferences.shouldShowThumbnails ? store.serverURL : nil,
                    shareNames: store.receivedShareNames,
                    isInspecting: store.isInfoFromSearch,
                    onInspect: inspect,
                    onOpen: { store.send(.searchResultButtonTapped($0)) },
                    fileActions: hitActions
                )
                if BrowseSearchFooter.isShown(store, isRegular: true) {
                    Divider()
                    BrowseSearchFooter(store: store, isRegular: true)
                }
            }
            .backgroundGradient()
        }

        private func inspect(_ result: SearchResultItem) {
            guard store.inspectedSearchResult?.id != result.id else { return }
            store.send(.searchResultInspected(result))
        }

        private func hitActions(_ result: SearchResultItem) -> some View {
            MacSearchHitMenu(
                result: result,
                isInOpenFolder: store.state.access(for: result.actionItem) != nil,
                onOpen: { store.send(.searchResultButtonTapped(result)) },
                onInfo: { store.send(.searchResultInspected(result)) },
                onShowInFolder: { store.send(.searchResultEnclosingFolderButtonTapped(result)) },
                launchFolder: LaunchFolderOption(
                    isLaunchFolder: store.launchFolder == result.id,
                    onToggle: { store.send(.launchFolderToggled(result.actionItem)) }
                ),
                fileActions: { fileActions(result.actionItem) }
            )
        }

        private var table: some View {
            MacBrowseTableView(
                items: store.displayedItems,
                sortOption: store.sortOption,
                sortDirection: store.sortDirection,
                onSortChanged: { store.send(.sortChanged($0, $1)) },
                selection: Binding(
                    get: { store.selectedItemIDs },
                    set: { store.send(.tableSelectionChanged($0)) }
                ),
                cutItemIDs: store.clipboard?.cutItemPaths ?? [],
                offlineItemIDs: store.offlineItemIDs,
                favoriteItemIDs: store.favoritePaths,
                launchFolderID: store.launchFolder,
                folderSizes: store.folderSizes,
                shouldShowThumbnails: store.preferences.shouldShowThumbnails,
                onOpen: onOpen,
                keyboardActions: BrowseKeyboardActions(
                    store: store,
                    shouldKeepClipboard: shouldKeepClipboard,
                    open: onOpen
                ),
                serverURL: store.serverURL,
                scope: store.cacheScope,
                canDropOnFolders: store.access?.canDelete ?? false,
                canExportFiles: store.access?.canDownload ?? false,
                onDropOnFolder: { ids, folder in store.send(.itemsDroppedOnFolder(ids: ids, folder: folder)) },
                onDropForeignItemsOnFolder: { items, folder in
                    store.send(.itemsDroppedFromOtherWindow(items, destination: folder.id))
                },
                canUploadToFolders: store.canUploadHere,
                onFilesDroppedOnFolder: { urls, folder in store.send(.uploads(.filesDroppedOnFolder(
                    urls,
                    folder: folder
                ))) },
                contextMenu: { ids in
                    MacBrowseTableContextMenu(
                        store: store,
                        ids: ids,
                        shouldKeepClipboard: shouldKeepClipboard,
                        isFilesPickerPresented: $isFilesPickerPresented
                    ) { fileActions($0) }
                },
                renamingItemID: store.renameSurface == .table ? store.renameSheetItem?.id : nil,
                onRenameCommit: { store.send(.renameConfirmed($0)) },
                onRenameCancel: { store.send(.renameCancelled) },
                personalSpace: store.shouldShowPersonalSpace ? .personalSpaceRow : nil,
                onOpenPersonalSpace: { store.send(.personalSpaceButtonTapped) },
                isPeeking: isPeeking,
                onPeek: { isPeeking = true },
                scrollTargetID: store.scrollTargetID,
                onScrollTargetShown: { store.send(.scrollTargetShown) }
            )
            .focusedSceneValue(\.browseViewOptions, BrowseViewOptions(
                sortOption: store.sortOption,
                sortDirection: store.sortDirection,
                setSortOption: { store.send(.sortOptionChanged($0)) },
                setSortDirection: { store.send(.sortDirectionChanged($0)) }
            ))
        }
    }

    #Preview("Table") {
        MacBrowseContentTable(
            store: Store(initialState: .preview(items: browsePreviewItems)) { BrowseFeature() },
            shouldKeepClipboard: true,
            isFilesPickerPresented: .constant(false),
            onOpen: { _ in },
            isPeeking: .constant(false),
            fileActions: { _ in EmptyView() }
        )
        .frame(width: 640, height: 360)
    }

    #Preview("Searching") {
        MacBrowseContentTable(
            store: Store(initialState: .preview(
                items: browsePreviewItems,
                mutate: { $0.search.searchQuery = "notes" }
            )) {
                BrowseFeature()
            },
            shouldKeepClipboard: true,
            isFilesPickerPresented: .constant(false),
            onOpen: { _ in },
            isPeeking: .constant(false),
            fileActions: { _ in EmptyView() }
        )
        .frame(width: 640, height: 360)
    }
#endif
