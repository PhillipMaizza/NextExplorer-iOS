#if os(iOS)
    import CoreModels
    import DesignSystem
    import FilesSupport
    import Foundation
    import Localization
    import SwiftUI

    struct BrowseSearchPadTable<Footer: View>: View {
        let lanes: [SearchLane]
        let results: SearchResultSections
        let isFailureBannerShown: Bool
        let isInspectorOpen: Bool
        let inspectedID: String?
        let favoritePaths: Set<String>
        let serverURL: URL?
        let shareNames: [String: String]
        let onOpen: (SearchResultItem) -> Void
        let onInspect: (SearchResultItem) -> Void
        let onShowInFolder: (SearchResultItem) -> Void
        let launchFolder: (SearchResultItem) -> LaunchFolderOption
        @ViewBuilder let footer: () -> Footer

        private enum Column: Hashable {
            case name
            case location
        }

        var body: some View {
            VStack(spacing: .zero) {
                table
                footer()
            }
        }

        private var table: some View {
            RegularTable(
                items: [SearchResultItem](),
                columns: [
                    RegularTableColumn(
                        id: Column.name,
                        title: L10n.Sort.name,
                        width: .flexible(min: BrowseTableMetrics.searchNameColumnMinWidth)
                    ),
                    RegularTableColumn(
                        id: Column.location,
                        title: L10n.FileInfo.rowLocation,
                        width: .flexible(min: BrowseTableMetrics.searchLocationColumnMinWidth)
                    ),
                ],
                inspectedID: inspectedID,
                sections: sections,
                onOpen: open
            ) { column, result in
                switch column {
                case .name:
                    SearchResultNameCell(
                        result: result,
                        isFavorite: favoritePaths.contains(result.id),
                        serverURL: serverURL
                    )
                case .location:
                    Text(InspectorLocation.trail(parent: result.path, shareNames: shareNames))
                        .truncationMode(.head)
                        .foregroundStyle(Color.regularChromeSecondary)
                }
            } menu: { result in
                MacSearchHitMenu(
                    result: result,
                    isInOpenFolder: false,
                    onOpen: { onOpen(result) },
                    onInfo: { onInspect(result) },
                    onShowInFolder: { onShowInFolder(result) },
                    launchFolder: launchFolder(result),
                    fileActions: { EmptyView() }
                )
            } swipeActions: { _ in
                EmptyView()
            }
        }

        private var sections: [RegularTableSection<SearchResultItem>] {
            if !lanes.isEmpty {
                return lanes.map { lane in
                    section(lane.id, lane.rows) { BrowseSearchLaneHeader(lane: lane) }
                }
            }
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
            if isInspectorOpen {
                guard inspectedID != result.id else { return }
                onInspect(result)
            } else {
                onOpen(result)
            }
        }
    }

    #Preview("Results") {
        let state = BrowseFeature.State.preview { state in
            state.search.searchQuery = "report"
            state.search.searchResults = [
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
        BrowseSearchPadTable(
            lanes: [],
            results: state.searchResultSections,
            isFailureBannerShown: false,
            isInspectorOpen: state.isInspectorOpen,
            inspectedID: state.inspectedSearchResult?.id,
            favoritePaths: state.favoritePaths,
            serverURL: nil,
            shareNames: state.receivedShareNames,
            onOpen: { _ in },
            onInspect: { _ in },
            onShowInFolder: { _ in },
            launchFolder: { _ in LaunchFolderOption(isLaunchFolder: false, onToggle: {}) }
        ) { EmptyView() }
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
            state.search.searchQuery = "beach"
            state.search.searchResults = [result]
            state.inspector.infoSource = .search(result)
        }
        BrowseSearchPadTable(
            lanes: [],
            results: state.searchResultSections,
            isFailureBannerShown: false,
            isInspectorOpen: state.isInspectorOpen,
            inspectedID: state.inspectedSearchResult?.id,
            favoritePaths: state.favoritePaths,
            serverURL: nil,
            shareNames: state.receivedShareNames,
            onOpen: { _ in },
            onInspect: { _ in },
            onShowInFolder: { _ in },
            launchFolder: { _ in LaunchFolderOption(isLaunchFolder: false, onToggle: {}) }
        ) { EmptyView() }
            .frame(width: 620, height: 500)
            .background(Color.regularCard)
            .regularPalette()
            .preferredColorScheme(.dark)
    }
#endif
