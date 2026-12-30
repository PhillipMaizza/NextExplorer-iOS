import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

/// Shown the instant "Get Info" is tapped, while `GET /api/metadata/*` is still in flight:
/// a separate, deliberately tiny sheet rather than a loading branch inside `FileInfoSheet`
/// itself: iOS doesn't reliably honor a `presentationDetents` change on an already presented
/// sheet (see `DSDynamicHeightSheet`), so growing one sheet from "spinner" to "full metadata"
/// gets stuck at the wrong height. Swapping to a *different* sheet identity once the fetch
/// resolves (`BrowseContentView.infoPhaseBinding`) gets a fresh presentation: and a fresh,
/// correctly measured height: instead.
public struct FileInfoLoadingSheet: View {
    let item: FileItem
    let serverURL: URL?
    let onDismiss: () -> Void

    public init(
        item: FileItem,
        serverURL: URL? = nil,
        onDismiss: @escaping () -> Void
    ) {
        self.item = item
        self.serverURL = serverURL
        self.onDismiss = onDismiss
    }

    public var body: some View {
        FileInfoSheet(
            item: item,
            metadata: FileMetadata(known: item),
            errorMessage: nil,
            serverURL: serverURL,
            isDateCreatedPending: true,
            onDismiss: onDismiss
        ) {
            if !pendingRows.isEmpty {
                DSFactCard {
                    ForEach(pendingRows, id: \.self) { label in
                        DSFactRow(label) { Text(label) }
                    }
                }
                .skeletonPage()
            }
        }
    }

    private var pendingRows: [String] {
        if item.isDirectory {
            [L10n.FileInfo.rowFiles, L10n.FileInfo.rowFolders, L10n.FileInfo.rowTotalSize]
        } else if item.isImage || item.isVideo {
            [L10n.FileInfo.rowDateTaken, L10n.FileInfo.rowDimensions]
        } else {
            []
        }
    }
}

private extension FileMetadata {
    init(known item: FileItem) {
        self.init(
            path: item.id,
            name: item.name,
            kind: item.kind,
            size: item.size,
            dateModified: item.dateModified,
            dateCreated: item.dateModified
        )
    }
}

#Preview {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            FileInfoLoadingSheet(
                item: FileItem(
                    name: SampleName.photos,
                    path: "",
                    dateModified: Date(),
                    size: 0,
                    kind: FileItem.directoryKind
                ),
                onDismiss: {}
            )
        }
}
