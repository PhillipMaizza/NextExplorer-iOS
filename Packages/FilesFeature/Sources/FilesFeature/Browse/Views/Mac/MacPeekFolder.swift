#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesClient
    import FilesPreview
    import FilesSupport
    import Localization
    import SampleData
    import SwiftUI

    struct MacPeekFolderSummaryKey: PreferenceKey {
        static let defaultValue: String? = nil

        static func reduce(value: inout String?, nextValue: () -> String?) {
            value = nextValue() ?? value
        }
    }

    struct MacPeekFolder: View {
        static let shownCount = 8

        let item: FileItem
        let serverURL: URL
        let shouldShowThumbnails: Bool
        let showsHiddenFiles: Bool

        @Dependency(\.filesClient) private var filesClient

        var body: some View {
            GalleryFetchedPage(
                isNear: true,
                failureMessage: L10n.EmptyState.loadFailed,
                fetch: { [filesClient, serverURL, path = item.id] in
                    try await filesClient.browse(serverURL, path).items
                },
                content: { listing($0) }
            )
        }

        @ViewBuilder
        private func listing(_ all: [FileItem]) -> some View {
            let items = Self.visible(all, showsHiddenFiles: showsHiddenFiles)
            if items.isEmpty {
                Text(L10n.EmptyState.folderEmpty)
                    .type(.body2(.regular), style: .secondary)
            } else {
                LazyVGrid(
                    columns: Array(
                        repeating: GridItem(.flexible(), spacing: .space16, alignment: .top),
                        count: MacPeekMetrics.columns
                    ),
                    spacing: .space16
                ) {
                    ForEach(items.prefix(Self.shownCount)) { child in
                        GridCellView(
                            item: child,
                            serverURL: serverURL,
                            shouldShowThumbnails: shouldShowThumbnails,
                            isFolderWell: true
                        )
                    }
                }
                .padding(.space24)
                .frame(maxHeight: .infinity, alignment: .top)
                .preference(key: MacPeekFolderSummaryKey.self, value: Self.summary(items))
            }
        }

        static func visible(_ items: [FileItem], showsHiddenFiles: Bool) -> [FileItem] {
            let shown = showsHiddenFiles ? items : items.filter { !isHiddenFileName($0.name) }
            return shown.sorted { lhs, rhs in
                if lhs.isDirectory != rhs.isDirectory {
                    return lhs.isDirectory
                }
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            }
        }

        static func summary(_ items: [FileItem]) -> String {
            let counts = FolderContentSummary.text(for: items) ?? ""
            let hidden = items.count - shownCount
            return hidden > 0 ? L10n.Browse.contentSummary(counts, L10n.FileInfo.moreSelected(hidden)) : counts
        }
    }

    private enum PreviewFixture {
        static let serverURL = SampleServer.cloudURL
        static let folder = FileItem(
            name: "Contracts",
            path: SampleName.documents,
            dateModified: .distantPast,
            size: 0,
            kind: FileItem.directoryKind
        )
    }

    #Preview("Folder") {
        MacPeekFolder(
            item: PreviewFixture.folder,
            serverURL: PreviewFixture.serverURL,
            shouldShowThumbnails: true,
            showsHiddenFiles: false
        )
        .frame(width: MacPeekMetrics.previewWidth, height: MacPeekMetrics.previewHeight)
        .background(Color.regularCard)
    }
#endif
