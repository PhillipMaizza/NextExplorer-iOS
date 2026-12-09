#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    private enum Metrics {
        static let nameMinWidth: CGFloat = 260
        static let locationMinWidth: CGFloat = 160
    }

    struct BrowseSearchPadTable: View {
        let store: StoreOf<BrowseFeature>

        private enum Column: Hashable {
            case name
            case location
        }

        var body: some View {
            VStack(spacing: .zero) {
                table
                if BrowseSearchFooter.isShown(store, isRegular: true) {
                    BrowseSearchFooter(store: store, isRegular: true)
                }
            }
        }

        private var table: some View {
            RegularTable(
                items: [SearchResultItem](),
                columns: [
                    RegularTableColumn(
                        id: Column.name,
                        title: L10n.Sort.name,
                        width: .flexible(min: Metrics.nameMinWidth)
                    ),
                    RegularTableColumn(
                        id: Column.location,
                        title: L10n.FileInfo.rowLocation,
                        width: .flexible(min: Metrics.locationMinWidth)
                    ),
                ],
                inspectedID: store.inspectedSearchResult?.id,
                sections: sections,
                onOpen: open
            ) { column, result in
                switch column {
                case .name:
                    SearchResultNameCell(
                        result: result,
                        isFavorite: store.favoritePaths.contains(result.id),
                        serverURL: store.preferences.shouldShowThumbnails ? store.serverURL : nil
                    )
                case .location:
                    Text(InspectorLocation.trail(parent: result.path, shareNames: store.receivedShareNames))
                        .truncationMode(.head)
                        .foregroundStyle(Color.regularChromeSecondary)
                }
            } menu: { result in
                MacSearchHitMenu(
                    result: result,
                    isInOpenFolder: false,
                    onOpen: { store.send(.searchResultTapped(result)) },
                    onInfo: { store.send(.searchResultInspected(result)) },
                    onShowInFolder: { store.send(.searchResultEnclosingFolderTapped(result)) },
                    fileActions: { EmptyView() }
                )
            } swipeActions: { _ in
                EmptyView()
            }
        }

        private var isFailureBannerShown: Bool {
            store.searchFailureMessage != nil
        }

        private var sections: [RegularTableSection<SearchResultItem>] {
            let lanes = store.searchLanes.filter(\.isShown)
            if !lanes.isEmpty {
                return lanes.map { lane in
                    section(lane.id, lane.rows) { BrowseSearchLaneHeader(lane: lane) }
                }
            }
            let results = store.searchResultSections
            guard results.isSplit else {
                return [section(L10n.Search.remote, results.remote) { EmptyView() }]
            }
            var sections = [section(L10n.Search.onDevice, results.onDevice) {
                BrowseRootSectionHeader(title: L10n.Search.onDevice)
            }]
            if !results.remote.isEmpty {
                sections.append(section(L10n.Search.remote, results.remote) {
                    BrowseRootSectionHeader(title: L10n.Search.remote)
                })
            }
            return sections
        }

        private func section(
            _ id: String,
            _ items: [SearchResultItem],
            @ViewBuilder header: () -> some View
        ) -> RegularTableSection<SearchResultItem> {
            RegularTableSection(
                id: id,
                items: items,
                header: isFailureBannerShown ? AnyView(EmptyView()) : AnyView(header())
            )
        }

        private func open(_ result: SearchResultItem) {
            if store.isInspectorOpen {
                guard store.inspectedSearchResult?.id != result.id else { return }
                store.send(.searchResultInspected(result))
            } else {
                store.send(.searchResultTapped(result))
            }
        }
    }

    #Preview("Results") {
        let state = BrowseFeature.State.preview { state in
            state.searchQuery = "report"
            state.searchResults = [
                SearchResultItem(
                    name: SampleName.quarterlyReport,
                    path: SampleName.documents,
                    kind: SearchResultItem.fileKind,
                    matchLine: "report",
                    matchLineNumber: 1,
                    isNameMatch: true,
                    isContentMatch: true
                ),
                SearchResultItem(
                    name: "Reports",
                    path: SampleName.projects,
                    kind: SearchResultItem.directoryKind,
                    isNameMatch: true
                ),
            ]
        }
        BrowseSearchPadTable(store: Store(initialState: state) { BrowseFeature() })
            .frame(width: 900, height: 500)
            .background(Color.regularCard)
            .regularPalette()
    }

    #Preview("Results, dark, inspecting") {
        let result = SearchResultItem(
            name: "Beach.jpg",
            path: SampleName.photos,
            kind: SearchResultItem.fileKind,
            isNameMatch: true
        )
        let state = BrowseFeature.State.preview { state in
            state.searchQuery = "beach"
            state.searchResults = [result]
            state.infoSource = .search(result)
        }
        BrowseSearchPadTable(store: Store(initialState: state) { BrowseFeature() })
            .frame(width: 620, height: 500)
            .background(Color.regularCard)
            .regularPalette()
            .preferredColorScheme(.dark)
    }
#endif
