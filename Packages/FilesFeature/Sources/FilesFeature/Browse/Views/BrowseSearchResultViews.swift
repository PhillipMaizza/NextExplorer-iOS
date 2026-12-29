import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

/// Search hits and browse rows share an `id` scheme (`path/name`), so `searchResultButtonTapped`
/// builds a `FileItem` whose id matches the hit: the `.zoom` source and the opening
/// spinner can key off the same value.
private struct BrowseSearchResultCell: View {
    let store: StoreOf<BrowseFeature>
    let row: SearchResultItem
    let isGrid: Bool
    let source: PreviewZoomContext

    var body: some View {
        Group {
            if isGrid {
                // A search hit reports no size of its own: it comes from this folder's listing or a
                // saved one, and a hit in neither says where it lives instead.
                let known = store.items[id: row.id] ?? store.searchSavedItems?[row.id]
                GridCellView(
                    name: row.name, isDirectory: row.isDirectory,
                    isFavorite: store.favoritePaths.contains(row.id), kind: row.displayKind,
                    size: known.flatMap { $0.isDirectory ? store.folderSizes[$0.id] : $0.size },
                    thumbnailFile: row.thumbnailFile,
                    serverURL: store.serverURL,
                    shouldShowThumbnails: store.preferences.shouldShowThumbnails,
                    matchedSource: source.source(for: row.id),
                    isOpening: store.state.isOpening(row.id),
                    subtitle: searchResultPlace(row)
                )
            } else {
                SearchResultRow(
                    result: row,
                    knownItem: store.items[id: row.id],
                    currentFolder: store.directoryPath,
                    isFavorite: store.favoritePaths.contains(row.id),
                    serverURL: store.serverURL,
                    shouldShowThumbnails: store.preferences.shouldShowThumbnails,
                    matchedSource: source.source(for: row.id),
                    isOpening: store.state.isOpening(row.id)
                )
            }
        }
    }
}

struct BrowseSearchResultActions: View {
    let store: StoreOf<BrowseFeature>
    let result: SearchResultItem

    @Environment(\.isRegularLayout) private var isRegularLayout

    var body: some View {
        let menu = SearchResultMenu(
            result: result,
            onOpen: { store.send(.searchResultButtonTapped(result)) },
            onShowInFolder: { store.send(.searchResultEnclosingFolderButtonTapped(result)) },
            launchFolder: LaunchFolderOption(
                isLaunchFolder: store.launchFolder == result.id,
                onToggle: { store.send(.launchFolderToggled(result.actionItem)) }
            )
        )
        #if os(iOS)
            if isRegularLayout {
                menu
            } else {
                Section { menu }
                let actions = FileActionsMenu(
                    store: store,
                    item: store.items[id: result.id] ?? result.actionItem,
                    onShare: { store.send(.shareTargetChanged($0)) }
                )
                if store.items[id: result.id] == nil {
                    actions.readActions
                } else {
                    actions.shortActions
                }
            }
        #else
            menu
        #endif
    }
}

struct BrowseSearchResultCells: View {
    let store: StoreOf<BrowseFeature>
    let results: [SearchResultItem]
    let source: PreviewZoomContext

    @Environment(\.isRegularLayout) private var isRegularLayout

    private var isPicking: Bool {
        isRegularLayout && store.isSelecting
    }

    var body: some View {
        ForEach(results) { result in
            Button {
                store.send(isPicking ? .itemSelectionToggled(result.id) : .searchResultButtonTapped(result))
            } label: {
                BrowseSearchResultCell(store: store, row: result, isGrid: true, source: source)
                    .dsGridTile(
                        isSelecting: isPicking,
                        isSelected: store.selectedItemIDs.contains(result.id)
                    )
            }
            .buttonStyle(DSPressableButtonStyle())
            .dsTapFlashSource(isEnabled: !isPicking)
            .contextMenu {
                if !isPicking {
                    BrowseSearchResultActions(store: store, result: result)
                }
            }
        }
    }
}

struct BrowseSearchResultRows: View {
    let store: StoreOf<BrowseFeature>
    let results: [SearchResultItem]
    let source: PreviewZoomContext

    var body: some View {
        ForEach(results) { result in
            DSFlashingListRow {
                Button {
                    store.send(.searchResultButtonTapped(result))
                } label: {
                    BrowseSearchResultCell(store: store, row: result, isGrid: false, source: source)
                }
                .buttonStyle(DSPressableButtonStyle())
                .contextMenu { BrowseSearchResultActions(store: store, result: result) }
                .listRowSeparator(result.id == results.first?.id ? .hidden : .visible, edges: .top)
                .listRowSeparator(result.id == results.last?.id ? .hidden : .visible, edges: .bottom)
            }
        }
    }
}

/// The note under a search's results: why it is short, how to see more, search everywhere, retry.
struct BrowseSearchFooter: View {
    let store: StoreOf<BrowseFeature>
    let isRegular: Bool

    var body: some View {
        SearchStatusFooter(
            message: Self.message(store, isRegular: isRegular),
            canShowMore: store.canShowMoreSearchResults && store.searchPhase != .loading
                && !store.isSearchingMyFilesAndVolumes,
            onShowMore: { store.send(.search(.searchShowMoreButtonTapped)) },
            onSearchEverywhere: Self.canOfferWiderSearch(store, isRegular: isRegular)
                ? { store.send(.search(.searchScopeChanged(.everywhere))) }
                : nil,
            searchQuery: store.searchQuery,
            onRetry: Self.failure(store, isRegular: isRegular) == nil
                ? nil
                : { store.send(.search(.searchRetryButtonTapped)) }
        )
    }

    static func isShown(_ store: StoreOf<BrowseFeature>, isRegular: Bool) -> Bool {
        message(store, isRegular: isRegular) != nil || canOfferWiderSearch(store, isRegular: isRegular)
    }

    private static func failure(_ store: StoreOf<BrowseFeature>, isRegular: Bool) -> String? {
        isRegular || store.isEverySearchLaneEmpty ? nil : store.searchFailureMessage
    }

    private static func message(_ store: StoreOf<BrowseFeature>, isRegular: Bool) -> String? {
        SearchStatusFooter.message(
            failure: failure(store, isRegular: isRegular),
            isTooShort: store.isSearchTermTooShort && !SearchStatusFooter.isTooShortNoteInHeader(isRegular: isRegular),
            shortfall: store.isSearchingMyFilesAndVolumes && store.searchShortfall != .stoppedEarly
                ? nil
                : store.searchShortfall
        )
    }

    /// A search in a folder can be widened to everywhere, unless the term is too short for the
    /// server to search at all.
    private static func canOfferWiderSearch(_ store: StoreOf<BrowseFeature>, isRegular: Bool) -> Bool {
        !isRegular && store.canWidenSearch && !store
            .isSearchTermTooShort && store.displayedSearchResults?.isEmpty == false
    }
}

struct BrowseSearchLaneHeader: View {
    let lane: SearchLane
    var isListHeader = false
    @Environment(\.isRegularLayout) private var isRegularLayout

    var body: some View {
        VStack(alignment: .leading, spacing: .space12) {
            HStack(spacing: .space8) {
                DSFieldLabel(lane.title)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: .space8)
                if lane.phase == .loading {
                    DSSpinner(size: .small)
                } else if lane.phase.errorMessage == nil, let onShowMore = lane.onShowMore {
                    Button(L10n.Browse.searchShowMore, action: onShowMore)
                        .type(.body3(.semibold), style: .link)
                        .buttonStyle(.borderless)
                }
                if !lane.rows.isEmpty {
                    Text(lane.rows.count.formatted())
                        .type(.body3(.semibold), style: .secondary)
                }
            }
            if isListHeader {
                failureNote.listCardWidth()
            } else {
                failureNote
            }
        }
    }

    @ViewBuilder
    private var failureNote: some View {
        if let failure = lane.phase.errorMessage {
            DSNote(
                failure,
                kind: .error,
                actionTitle: lane.onRetry == nil ? nil : L10n.Common.retry,
                actionStyle: isRegularLayout ? .button : .link
            ) { lane.onRetry?() }
        }
    }
}
