#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSupport
    import Localization
    import SwiftUI

    struct FavoritesSearchPadTable: View {
        let store: StoreOf<FavoritesFeature>

        private enum Column: Hashable {
            case name
            case location
        }

        private var sections: [RegularTableSection<SearchResultItem>] {
            let results = store.searchResultSections
            guard results.isSplit else {
                return [RegularTableSection(
                    id: L10n.Search.remote,
                    items: results.remote,
                    header: AnyView(EmptyView())
                )]
            }
            var sections = [RegularTableSection(
                id: L10n.Search.onDevice,
                items: results.onDevice,
                header: AnyView(BrowseRootSectionHeader(title: L10n.Search.onDevice))
            )]
            if !results.remote.isEmpty {
                sections.append(RegularTableSection(
                    id: L10n.Search.remote,
                    items: results.remote,
                    header: AnyView(BrowseRootSectionHeader(title: L10n.Search.remote))
                ))
            }
            return sections
        }

        var body: some View {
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
                sections: sections,
                onOpen: { store.send(.searchResultButtonTapped($0)) }
            ) { column, result in
                switch column {
                case .name:
                    SearchResultNameCell(
                        result: result,
                        isFavorite: store.favorites.contains { $0.path == result.id },
                        serverURL: store.preferences.shouldShowThumbnails ? store.serverURL : nil
                    )
                case .location:
                    Text(InspectorLocation.trail(parent: result.path))
                        .truncationMode(.head)
                        .foregroundStyle(Color.regularChromeSecondary)
                }
            } menu: { result in
                SearchResultMenu(
                    result: result,
                    onOpen: { store.send(.searchResultButtonTapped(result)) },
                    onShowInFolder: { store.send(.searchResultEnclosingFolderButtonTapped(result)) },
                    launchFolder: LaunchFolderOption(
                        isLaunchFolder: store.launchFolder == result.id,
                        onToggle: { store.send(.launchFolderToggleButtonTapped(path: result.id)) }
                    )
                )
            } swipeActions: { _ in
                EmptyView()
            }
        }
    }

    #Preview("Results") {
        FavoritesSearchPadTable(store: previewStore(
            results: [
                SearchResultItem(
                    name: SampleName.budgetXLSX,
                    path: SampleName.documents,
                    kind: "file",
                    isNameMatch: true
                ),
                SearchResultItem(name: "budget-2025.pdf", path: "Archive", kind: "file", isNameMatch: true),
            ],
            phase: .loaded
        ))
        .environment(\.screen, .padLandscape)
    }
#endif
