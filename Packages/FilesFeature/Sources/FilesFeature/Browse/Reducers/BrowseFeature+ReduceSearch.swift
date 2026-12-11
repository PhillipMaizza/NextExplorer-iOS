import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import NetworkClient
import SwiftUI

extension BrowseFeature {
    func reduceSearch(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .rowTapped(item):
            if !state.isPreviewOutsideListing, state.items[id: item.id] == nil, let hit = state.searchHit(id: item.id) {
                return .send(.searchResultTapped(hit))
            }
            guard item.isDirectory else {
                // Google Drive stub files (`.gsheet`, `.gdoc`, …) link out to a real
                // Google document: open that, don't show the JSON stub.
                if item.isGoogleDocsPointer {
                    return openGoogleDocsPointer(state, item: item)
                }
                // Sets `previewItem` unconditionally so the viewer presents immediately.
                // • Files the app has no viewer for (archives it can't browse, known
                //   binaries, undecodable video) get `UnsupportedFilePreviewView`: the
                //   name/type/size + download/share actions, no fetch.
                // • Streamable media (video/audio) plays live from `FilesClient.previewURL`.
                // • Images/RAW load themselves per page in the gallery view.
                // • Browsable archives (.zip/.rar) list themselves in `ArchiveBrowserView`.
                // Only PDFs and plain text files need a fetch here.
                state.previewItem = item
                state.isPreviewEditing = false
                if state.canOpenInOfficeEditor(item) {
                    state.officeEditor = OfficeEditorFeature.State(item: item, serverURL: state.serverURL)
                    return .none
                }
                return openPreview(&state, item: item)
            }
            return .send(.delegate(.openFolder(item)))

        case let .previewWithoutEditorTapped(item):
            state.previewItem = item
            state.isPreviewEditing = false
            return openPreview(&state, item: item)

        default:
            return reduceFolderFilters(&state, action)
        }
    }

    func reduceFolderFilters(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .folderCategoryToggled(category):
            state.selectedFolderCategories.formSymmetricDifference([category])
            // A pick the filter hides is dropped, so a bulk action never reaches a file off screen.
            state.selectedItemIDs.formIntersection(state.displayedItems.ids)
            return .none

        case .folderFilterCleared:
            state.selectedFolderCategories = []
            return .none

        case let .searchResultInspected(result):
            guard state.isSearching else { return .none }
            let load = loadInfo(&state, item: result.actionItem)
            state.infoSource = .search(result)
            return load

        default:
            return reduceSearchHits(&state, action)
        }
    }

    func reduceSearchHits(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .searchResultTapped(result):
            guard !result.isDirectory else {
                // Opening a folder ends the search, as in Finder, so the search never carries
                // into the folder it opens.
                state.searchQuery = ""
                return .merge(
                    search(&state),
                    .send(.delegate(.openPath(path: result.id, title: result.name)))
                )
            }
            // The same preview routing a browse row tap uses.
            // A pinned copy opens first: the hit knows no size or date, so it takes the copy's own.
            let pinned = offlineFileStore.pinned(to: state.cacheScope)
            let item = pinned.matchingPinnedCopy(result.previewItem(openedAt: date.now))
            state.isPreviewOutsideListing = true
            // The hit is not in the listing the offline marks come from, so its preview would
            // offer to keep a file that already is. Marked here, its removal is offered instead.
            if pinned.pinnedRoots().contains(where: { $0.path == item.id }) {
                state.offlinePinnedItemIDs.insert(item.id)
                state.offlineItemIDs.insert(item.id)
            } else if pinned.coveringRoot(of: item.id) != nil {
                state.offlineItemIDs.insert(item.id)
            }
            return .send(.rowTapped(item))

        default:
            return reduceSort(&state, action)
        }
    }

    func reduceSort(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .sortOptionChanged(option):
            return saveSort(&state, option: option, direction: state.sortDirection)

        case let .sortDirectionChanged(direction):
            return saveSort(&state, option: state.sortOption, direction: direction)

        case let .sortChanged(option, direction):
            return saveSort(&state, option: option, direction: direction)

        case let .folderSortSaved(path, sort):
            state.$preferences.withLock { $0.setFolderSort(sort, for: path) }
            return .none

        default:
            return .none
        }
    }
}

extension BrowseFeature {
    func reduceSearchInspector(_ state: inout State, _ action: Action) -> Effect<Action> {
        guard case let .search(.searchQueryChanged(query)) = action else { return .none }
        let term = SearchTerm(query)
        guard term != SearchTerm(state.searchQuery) else { return .none }
        let closes = (!state.isSearching && state.isInspectorOpen) || (term.isEmpty && state.isInfoFromSearch)
        return closes ? closeInfo(&state) : .none
    }

    func search(_ state: inout State) -> Effect<Action> {
        let closesInspector = SearchTerm(state.searchQuery).isEmpty && state.isInfoFromSearch
            ? closeInfo(&state)
            : .none
        return .merge(closesInspector, BrowseSearchFeature().search(&state.searchContext).map(Action.search))
    }

    func refreshSearch(_ state: inout State) -> Effect<Action> {
        BrowseSearchFeature().refreshSearch(&state.searchContext).map(Action.search)
    }

    func listingChanged(_ state: inout State) {
        BrowseSearchFeature().listingChanged(&state.searchContext)
    }

    func saveSort(_ state: inout State, option: SortOption, direction: SortDirection) -> Effect<Action> {
        let sort = FolderSort(field: option.rawValue, isAscending: direction == .ascending)
        let path = FolderSort.folderKey(state.directoryPath)
        guard !path.isEmpty else {
            state.rootSort = sort
            return .none
        }
        state.$preferences.withLock { $0.setFolderSort(sort, for: path) }
        let serverURL = state.serverURL
        let filesClient = filesClient
        let cacheScopeSource = cacheScopeSource
        let askingScope = state.cacheScope
        return .run { send in
            guard let echoed = try? await filesClient.saveFolderSort(serverURL, path, sort),
                  cacheScopeSource.current() == askingScope
            else { return }
            await send(.folderSortSaved(path: path, echoed))
        }
        .cancellable(id: state.cancelID(.folderSort(path)), cancelInFlight: true)
    }
}
