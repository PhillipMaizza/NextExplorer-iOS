import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Localization
import SwiftUI

struct BrowseListContent<Menu: View>: View {
    let store: StoreOf<BrowseFeature>
    let source: BrowsePreviewSource
    let shouldKeepClipboard: Bool
    let bottomClearance: CGFloat
    let scrollTargetID: String?
    let onTap: (FileItem) -> Void
    @ViewBuilder let menu: (FileItem) -> Menu
    @Environment(\.isRegularLayout) private var isRegularLayout

    private var isFailureBannerShown: Bool {
        isRegularLayout && store.searchFailureMessage != nil
    }

    var body: some View {
        ScrollViewReader { proxy in
            DSGroupedList {
                if store.shouldShowPersonalSpace {
                    Section {
                        PersonalSpaceRow { store.send(.personalSpaceButtonTapped) }
                            .listRowBackground(Color.backgroundSecondary)
                    } header: {
                        BrowseRootSectionHeader(title: L10n.Browse.sectionPersonal).listTitleEdge()
                    }
                }
                if store.isSearching {
                    let sections = store.searchResultSections
                    let lanes = store.shownSearchLanes
                    if !lanes.isEmpty {
                        ForEach(lanes) { lane in
                            Section {
                                BrowseSearchResultRows(store: store, results: lane.rows, source: source)
                            } header: {
                                if !isFailureBannerShown {
                                    BrowseSearchLaneHeader(lane: lane, isListHeader: true).listTitleEdge()
                                }
                            }
                        }
                    } else if sections.isSplit {
                        Section {
                            BrowseSearchResultRows(store: store, results: sections.onDevice, source: source)
                        } header: {
                            if !isFailureBannerShown {
                                BrowseRootSectionHeader(title: L10n.Search.onDevice).listTitleEdge()
                            }
                        }
                        if !sections.remote.isEmpty {
                            Section {
                                BrowseSearchResultRows(store: store, results: sections.remote, source: source)
                            } header: {
                                BrowseRootSectionHeader(title: L10n.Search.remote).listTitleEdge()
                            }
                        }
                    } else {
                        Section { BrowseSearchResultRows(store: store, results: sections.remote, source: source) }
                    }
                } else {
                    Section {
                        BrowseFolderRows(store: store, source: source, onTap: onTap, menu: menu)
                    } header: {
                        if store.shouldShowPersonalSpace {
                            BrowseRootSectionHeader(title: L10n.Browse.locations).listTitleEdge()
                        }
                    }
                }
                if store.isSearching, BrowseSearchFooter.isShown(store, isRegular: isRegularLayout) {
                    BrowseSearchFooter(store: store, isRegular: isRegularLayout)
                        .padding(.horizontal, -.space16)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
                BrowsePasteTarget(store: store, shouldKeepClipboard: shouldKeepClipboard, isListRow: true)
            }
            .listStyle(.insetGrouped)
            .contentMargins(.top, .space4, for: .scrollContent)
            .groupedListRowHover()
            .scrollContentBackground(.hidden)
            // Scrolling the results dismisses the search keyboard, the expected gesture when the
            // results fill the screen and tapping a row would navigate rather than just defocus.
            .scrollDismissesKeyboard(.immediately)
            .dragToSelect(
                isEnabled: store.isSelecting && !store.isSearching,
                selection: store.selectedItemIDs,
                order: { store.displayedItems.map(\.id) },
                onChange: { store.send(.selectionSwept($0)) }
            )
            .backgroundGradient(bottomEdge: .faded)
            .safeAreaPadding(.bottom, bottomClearance)
            .scrollGalleryPageIntoView(proxy, id: scrollTargetID)
            .scrollHighlightIntoView(proxy, id: store.highlightedItemID)
        }
    }
}

/// A folder or its search results as a grid of tiles: folders as roomy cards first, then the files
/// at the grid size the user picked. Folders always sort first, so the split keeps the sort order.
struct BrowseGridContent<Menu: View>: View {
    let store: StoreOf<BrowseFeature>
    let source: BrowsePreviewSource
    let shouldKeepClipboard: Bool
    let bottomClearance: CGFloat
    let scrollTargetID: String?
    let onTap: (FileItem) -> Void
    @ViewBuilder let menu: (FileItem) -> Menu
    @Environment(\.isRegularLayout) private var isRegularLayout

    var body: some View {
        // Bind once: `displayedItems` filters + localized sorts on every read, and the groups carry
        // the result for the ForEach and the animation value alike.
        let groups = store.gridGroups
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: FileGridMetrics.sectionSpacing) {
                    if store.isSearching {
                        searchCells
                    } else {
                        if store.shouldShowPersonalSpace {
                            section(L10n.Browse.sectionPersonal) {
                                FileGrid(.folders) {
                                    PersonalSpaceGridCell { store.send(.personalSpaceButtonTapped) }
                                }
                            }
                        }
                        if !groups.folders.isEmpty {
                            section(store.shouldShowPersonalSpace ? L10n.Browse.locations : L10n.Grid.sectionFolders) {
                                FileGrid(.folders) {
                                    cells(groups.folders)
                                }
                            }
                        }
                        if !groups.files.isEmpty {
                            section(L10n.Grid.sectionFiles) {
                                FileGrid {
                                    cells(groups.files)
                                }
                            }
                        }
                    }
                }
                // An empty folder has no grid to stretch the column, which would shrink to its
                // margins and leave the screen behind it showing.
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(FileGridMetrics.margin)
                .animation(
                    DSMotion.listDiff,
                    value: groups.items
                )
                .animation(
                    DSMotion.listDiff,
                    value: store.displayedSearchResults
                )
                if store.isSearching, BrowseSearchFooter.isShown(store, isRegular: isRegularLayout) {
                    BrowseSearchFooter(store: store, isRegular: isRegularLayout)
                        .padding(.horizontal, isRegularLayout ? .space8 : .zero)
                }
                BrowsePasteTarget(store: store, shouldKeepClipboard: shouldKeepClipboard)
            }
            .scrollDismissesKeyboard(.immediately)
            .dragToSelect(
                isEnabled: store.isSelecting && !store.isSearching,
                selection: store.selectedItemIDs,
                order: { store.displayedItems.map(\.id) },
                onChange: { store.send(.selectionSwept($0)) }
            )
            .backgroundGradient(bottomEdge: .faded)
            .safeAreaPadding(.bottom, bottomClearance)
            .dismissKeyboardOnTap()
            .scrollGalleryPageIntoView(proxy, id: scrollTargetID)
            .scrollHighlightIntoView(proxy, id: store.highlightedItemID)
        }
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: FileGridMetrics.headerSpacing) {
            BrowseRootSectionHeader(title: title)
            content()
        }
    }

    private func cells(_ items: IdentifiedArrayOf<FileItem>) -> some View {
        BrowseGridCells(store: store, items: items, source: source, onTap: onTap, menu: menu)
    }

    @ViewBuilder
    private var searchCells: some View {
        let sections = store.searchResultSections
        let lanes = store.shownSearchLanes
        if !lanes.isEmpty {
            ForEach(lanes) { lane in
                VStack(alignment: .leading, spacing: FileGridMetrics.headerSpacing) {
                    BrowseSearchLaneHeader(lane: lane)
                    FileGrid {
                        BrowseSearchResultCells(store: store, results: lane.rows, source: source)
                    }
                }
            }
        } else if sections.isSplit {
            section(L10n.Search.onDevice) {
                FileGrid {
                    BrowseSearchResultCells(store: store, results: sections.onDevice, source: source)
                }
            }
            if !sections.remote.isEmpty {
                section(L10n.Search.remote) {
                    FileGrid {
                        BrowseSearchResultCells(store: store, results: sections.remote, source: source)
                    }
                }
            }
        } else {
            FileGrid {
                BrowseSearchResultCells(store: store, results: sections.remote, source: source)
            }
        }
    }
}
