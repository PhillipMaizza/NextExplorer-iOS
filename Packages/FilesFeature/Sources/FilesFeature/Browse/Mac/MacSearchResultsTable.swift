#if os(macOS)
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    private enum Metrics {
        static let locationColumnMinWidth: CGFloat = 200
    }

    /// Browse search results as a Mac table, like the folder it searches: the name with the
    /// matched line under it, and where the hit lives. Double click or Return opens it. Results kept
    /// on this device head the table under "On device", the rest follow under "Remote".
    struct MacSearchResultsTable<FileActions: View>: View {
        let sections: SearchResultSections
        var elsewhere: [SearchResultItem] = []
        var elsewhereNote: AttributedString?
        var lanes: [SearchLane] = []
        let favoritePaths: Set<String>
        var serverURL: URL?
        var shareNames: [String: String] = [:]
        var isInspecting = false
        var onInspect: (SearchResultItem) -> Void = { _ in }
        let onOpen: (SearchResultItem) -> Void
        @ViewBuilder var fileActions: (SearchResultItem) -> FileActions

        @State private var selection: Set<SearchResultItem.ID> = []
        @State private var sortOrder: [KeyPathComparator<SearchResultItem>] = []
        @FocusState private var isFocused: Bool

        private var results: [SearchResultItem] {
            sections.onDevice + sections.remote + elsewhere + lanes.flatMap(\.rows)
        }

        var body: some View {
            Table(of: SearchResultItem.self, selection: $selection, sortOrder: $sortOrder) {
                TableColumn(L10n.Sort.name, value: \.name) { result in
                    SearchResultNameCell(
                        result: result,
                        isFavorite: favoritePaths.contains(result.id),
                        serverURL: serverURL
                    )
                    .frame(height: BoardTableMetrics.cellHeight + .space4)
                    .rowTag(result.id)
                }
                .width(min: BrowseTableMetrics.nameColumnMinWidth)
                TableColumn(L10n.FileInfo.rowLocation, value: \.path) { result in
                    Text(InspectorLocation.trail(parent: result.path, shareNames: shareNames))
                        .lineLimit(1)
                        .truncationMode(.head)
                        .foregroundStyle(.secondary)
                }
                .width(min: Metrics.locationColumnMinWidth)
            } rows: {
                if !lanes.isEmpty {
                    ForEach(lanes.filter(\.isShown)) { lane in
                        Section {
                            ForEach(sorted(lane.rows)) { TableRow($0) }
                        } header: {
                            MacSearchLaneHeader(lane: lane)
                        }
                    }
                } else if sections.isSplit {
                    Section(L10n.Search.onDevice) {
                        ForEach(sorted(sections.onDevice)) { TableRow($0) }
                    }
                    if !sections.remote.isEmpty {
                        Section(L10n.Search.remote) {
                            ForEach(sorted(sections.remote)) { TableRow($0) }
                        }
                    }
                } else {
                    ForEach(sorted(sections.remote)) { TableRow($0) }
                }
                if !elsewhere.isEmpty {
                    Section {
                        ForEach(sorted(elsewhere)) { TableRow($0) }
                    } header: {
                        MacElsewhereSectionHeader(note: elsewhereNote, count: elsewhere.count)
                    }
                }
            }
            .tableContextMenu(selection: selection, menu: { ids in
                // Finder's search results menu: open the hit, show where it lives, copy its path.
                if ids.count == 1, let result = results.first(where: { $0.id == ids.first }) {
                    fileActions(result)
                }
            }, primaryAction: { ids in
                open(ids)
            })
            .boardTable()
            .onChange(of: selection) { inspectSelection() }
            .onChange(of: isInspecting) { inspectSelection() }
            .focused($isFocused)
            .openShortcut(isEnabled: isFocused) { open(selection) }
        }

        private func inspectSelection() {
            guard isInspecting, selection.count == 1,
                  let result = results.first(where: { $0.id == selection.first }) else { return }
            onInspect(result)
        }

        private func open(_ ids: Set<SearchResultItem.ID>) {
            guard ids.count == 1, let result = results.first(where: { $0.id == ids.first }) else { return }
            onOpen(result)
        }

        private func sorted(_ results: [SearchResultItem]) -> [SearchResultItem] {
            sortOrder.isEmpty ? results : results.sorted(using: sortOrder)
        }
    }

    #Preview("Results, one on the device") {
        MacSearchResultsTable(
            sections: SearchResultSections([
                SearchResultItem(name: "Trips", path: SampleName.photos, kind: "dir", isNameMatch: true),
                SearchResultItem(
                    name: "Beach.jpg",
                    path: "Photos/Trips",
                    kind: "file",
                    isNameMatch: true,
                    isContentMatch: true
                ),
                SearchResultItem(
                    name: SampleName.quarterlyReport, path: SampleName.documents, kind: "file",
                    matchLine: "    vacation budget", matchLineNumber: 12, isNameMatch: false, isContentMatch: true
                ),
            ], onDeviceIDs: ["Photos/Trips/Beach.jpg"]),
            favoritePaths: ["Photos/Trips"],
            serverURL: URL(string: "https://cloud.example.com"),
            onOpen: { _ in },
            fileActions: { _ in EmptyView() }
        )
        .previewCanvas(.table)
    }

    #Preview("Empty") {
        MacSearchResultsTable(
            sections: SearchResultSections([], onDeviceIDs: []),
            favoritePaths: [],
            onOpen: { _ in },
            fileActions: { _ in EmptyView() }
        )
        .previewCanvas(.table)
    }
#endif
