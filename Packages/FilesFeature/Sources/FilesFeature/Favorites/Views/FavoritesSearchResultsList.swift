import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SampleData
import SwiftUI

/// Favorites' recursive file search results, in place of the favorites list while a term the
/// server searches is typed: skeleton rows until the first answer, then the hits, those kept on this
/// device first under "On device". Tapping a hit opens it; a long press can show the folder it lives in.
struct FavoritesSearchResultsList: View {
    let store: StoreOf<FavoritesFeature>
    /// The screen's state: skeleton rows while `.loading`, list diffs animated only in `.content`.
    let phase: ListPhase
    var loadingStage = LoadingStage.due
    @Binding var pullOffset: CGFloat
    /// The screen's preview zoom, so an opened hit grows from its row.
    var zoom: PreviewZoomContext?
    #if os(iOS)
        @Environment(\.isRegularLayout) private var isRegularLayout
    #endif

    var body: some View {
        content
            .task(id: store.search.fileSearchResults?.ids.elements) {
                store.send(.search(.computeSearchOnDevice))
            }
    }

    @ViewBuilder
    private var content: some View {
        #if os(macOS)
            if phase == .loading {
                BrowseDelayedSkeleton { ColumnsTableSkeleton(columns: SkeletonColumn.search) }
            } else {
                VStack(spacing: 0) {
                    MacSearchScopeBar(
                        availableCategories: store.availableSearchCategories,
                        counts: store.searchCategoryCounts,
                        selectedCategories: store.search.selectedSearchCategories,
                        onToggle: { store.send(.search(.searchCategoryToggled($0))) },
                        onShowAll: { store.send(.search(.searchFilterCleared)) }
                    )
                    MacSearchResultsTable(
                        sections: store.searchResultSections,
                        favoritePaths: Set(store.favorites.map(\.path)),
                        serverURL: store.preferences.shouldShowThumbnails ? store.serverURL : nil,
                        onOpen: { store.send(.searchResultButtonTapped($0)) },
                        fileActions: { result in
                            SearchResultMenu(
                                result: result,
                                onOpen: { store.send(.searchResultButtonTapped(result)) },
                                onShowInFolder: { store.send(.searchResultEnclosingFolderButtonTapped(result)) },
                                launchFolder: LaunchFolderOption(
                                    isLaunchFolder: store.launchFolder == result.id,
                                    onToggle: { store.send(.launchFolderToggleButtonTapped(path: result.id)) }
                                )
                            )
                        }
                    )
                }
                .backgroundGradient(bottomEdge: .faded)
            }
        #elseif os(iOS)
            if isRegularLayout {
                if phase == .loading {
                    BrowseDelayedSkeleton { ColumnsTableSkeleton(columns: SkeletonColumn.search) }
                } else {
                    FavoritesSearchPadTable(store: store)
                }
            } else {
                list
            }
        #endif
    }

    private var list: some View {
        let sections = store.searchResultSections
        return DSGroupedList {
            if phase == .loading {
                if loadingStage == .due {
                    SkeletonFileRows(entries: FavoritesSkeleton.searchEntries)
                }
            } else if sections.isSplit {
                Section {
                    rows(sections.onDevice)
                } header: {
                    BrowseRootSectionHeader(title: L10n.Search.onDevice).listTitleEdge()
                }
                if !sections.remote.isEmpty {
                    Section {
                        rows(sections.remote)
                    } header: {
                        BrowseRootSectionHeader(title: L10n.Search.remote).listTitleEdge()
                    }
                }
            } else {
                rows(sections.remote)
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.top, .space4, for: .scrollContent)
        .scrollContentBackground(.hidden)
        .backgroundGradient(bottomEdge: .faded)
        .scrollPullOffset($pullOffset)
        .dismissKeyboardOnTap()
    }

    private func rows(_ results: [SearchResultItem]) -> some View {
        let firstID = results.first?.id
        let lastID = results.last?.id
        return ForEach(results) { result in
            DSFlashingListRow {
                Button {
                    store.send(.searchResultButtonTapped(result))
                } label: {
                    SearchResultRow(result: result, matchedSource: zoom?.source(for: result.id))
                }
                .buttonStyle(DSPressableButtonStyle())
                .contextMenu {
                    SearchResultMenu(
                        result: result,
                        onOpen: { store.send(.searchResultButtonTapped(result)) },
                        onShowInFolder: { store.send(.searchResultEnclosingFolderButtonTapped(result)) },
                        launchFolder: LaunchFolderOption(
                            isLaunchFolder: store.launchFolder == result.id,
                            onToggle: { store.send(.launchFolderToggleButtonTapped(path: result.id)) }
                        )
                    )
                }
                .listRowSeparator(result.id == firstID ? .hidden : .visible, edges: .top)
                .listRowSeparator(result.id == lastID ? .hidden : .visible, edges: .bottom)
            }
        }
    }
}

enum FavoritesSkeleton {
    static let searchEntries = [
        (6, 18), (12, 22), (4, 15), (9, 20), (15, 17), (7, 23), (11, 16), (5, 19), (13, 21), (8, 14),
    ].map { name, location in
        SkeletonEntry(name: SkeletonEntry.text(name), subtitle: SkeletonEntry.text(location))
    }

    static let entries = [
        (6, 7), (12, 5), (4, 8), (9, 6), (15, 7), (7, 5), (11, 8), (5, 6), (13, 7), (8, 5),
    ].map { name, size in
        SkeletonEntry(name: SkeletonEntry.text(name), isDirectory: true, subtitle: SkeletonEntry.text(size))
    }
}

@MainActor
func previewStore(
    results: [SearchResultItem]?,
    phase: DataPhase,
    onDeviceIDs: Set<String> = []
) -> StoreOf<FavoritesFeature> {
    var state = FavoritesFeature
        .State(serverURL: SampleServer.url)
    state.search.searchQuery = "budget"
    state.search.fileSearchResults = results.map { IdentifiedArray(uniqueElements: $0) }
    state.search.searchPhase = phase
    state.search.searchOnDeviceIDs = onDeviceIDs
    return Store(initialState: state) { EmptyReducer() }
}

#Preview("Loading") {
    FavoritesSearchResultsList(
        store: previewStore(results: nil, phase: .loading),
        phase: .loading,
        pullOffset: .constant(0)
    )
}

#Preview("Results") {
    FavoritesSearchResultsList(
        store: previewStore(results: [
            SearchResultItem(
                name: SampleName.budgetXLSX,
                path: SampleName.documents,
                kind: "file",
                isNameMatch: true
            ),
            SearchResultItem(
                name: SampleName.notesMarkdown,
                path: SampleName.documents,
                kind: "file",
                matchLine: "budget for the trip",
                matchLineNumber: 12,
                isContentMatch: true
            ),
        ], phase: .loaded),
        phase: .content,
        pullOffset: .constant(0)
    )
}

#Preview("Results, one on the device") {
    FavoritesSearchResultsList(
        store: previewStore(
            results: [
                SearchResultItem(
                    name: SampleName.budgetXLSX,
                    path: SampleName.documents,
                    kind: "file",
                    isNameMatch: true
                ),
                SearchResultItem(name: "budget-2025.pdf", path: "Archive", kind: "file", isNameMatch: true),
            ],
            phase: .loaded,
            onDeviceIDs: ["Documents/budget.xlsx"]
        ),
        phase: .content,
        pullOffset: .constant(0)
    )
}
