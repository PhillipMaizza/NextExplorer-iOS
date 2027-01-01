#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesClient
    import FilesSupport
    import Localization
    import SwiftUI

    struct MacElsewhereResults<FileActions: View>: View {
        let elsewhere: [SearchResultItem]
        let searchQuery: String
        let favoritePaths: Set<String>
        let serverURL: URL?
        let shareNames: [String: String]
        let onOpen: (SearchResultItem) -> Void
        let onShowEverywhere: () -> Void
        @Environment(\.regularTextScale) var regularTextScale
        @ViewBuilder let fileActions: (SearchResultItem) -> FileActions

        var body: some View {
            VStack(spacing: 0) {
                MacSearchResultsTable(
                    sections: SearchResultSections([], onDeviceIDs: []),
                    elsewhere: elsewhere,
                    elsewhereNote: note,
                    favoritePaths: favoritePaths,
                    serverURL: serverURL,
                    shareNames: shareNames,
                    onOpen: onOpen,
                    fileActions: fileActions
                )
                HStack {
                    Spacer(minLength: .space8)
                    Button(L10n.Search.showAllEverywhere, action: onShowEverywhere)
                        .buttonStyle(.regularDS(.secondary, size: .small))
                }
                .padding(.horizontal, .space12)
                .padding(.vertical, .space8)
            }
            .backgroundGradient()
        }

        private var note: AttributedString {
            let term = SearchTerm(searchQuery).text
            var note = AttributedString(L10n.Search.nothingInThisFolder(term))
            if let range = note.range(of: term) {
                note[range].foregroundColor = Color.primaryDS
                note[range].font = Typography.TextType.body3(.bold).font(scale: regularTextScale).weight(.bold)
            }
            return note
        }
    }

    struct MacElsewhereSectionHeader: View {
        let note: AttributedString?
        let count: Int

        var body: some View {
            VStack(alignment: .leading, spacing: 0) {
                if let note {
                    Text(note)
                        .type(.body3(.regular), style: .secondary)
                        .lineLimit(2)
                        .padding(.vertical, .space12)
                    Divider()
                }
                HStack(spacing: .space8) {
                    Text(L10n.Search.inOtherFolders)
                        .type(.body3(.bold), style: .primaryOnSurface)
                    Spacer(minLength: .space8)
                    Text(count.formatted())
                        .type(.body3(.semibold), style: .secondary)
                }
                .padding(.top, .space12)
                .padding(.bottom, .space4)
            }
        }
    }

    #Preview("In other folders") {
        let state = BrowseFeature.State.preview { state in
            state.search.searchQuery = "readme"
            state.search.elsewherePhase = .loaded
            state.search.elsewhereResults = [
                SearchResultItem(name: "readme.txt", path: "Files/05 Text and Code", kind: "file", isNameMatch: true),
                SearchResultItem(name: "readme.txt", path: "Files/qa-bundle", kind: "file", isNameMatch: true),
            ]
        }
        MacElsewhereResults(
            elsewhere: state.elsewhereResults,
            searchQuery: state.searchQuery,
            favoritePaths: state.favoritePaths,
            serverURL: nil,
            shareNames: state.receivedShareNames,
            onOpen: { _ in },
            onShowEverywhere: {}
        ) { _ in EmptyView() }
            .previewCanvas(.table)
    }
#endif
