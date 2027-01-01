import AppStorageKeys
import CoreModels
import DesignSystem
import FilesSupport
import SwiftUI

private enum Constants {
    static let width: CGFloat = 240
}

/// What a long press lifts above an item's menu: the item's thumbnail (or its icon) at a size
/// that can be seen, with its name, as the Files and Photos apps show.
struct FileContextMenuPreview: View {
    let item: FileItem
    let serverURL: URL
    let shouldShowThumbnails: Bool
    @AppStorage(AppStorageKeys.dateDisplayFormat) private var dateFormatRaw = DateDisplayFormat.system.rawValue

    private var dateFormat: DateDisplayFormat {
        DateDisplayFormat(rawValue: dateFormatRaw) ?? .system
    }

    var body: some View {
        Group {
            if item.isDirectory {
                VStack(alignment: .leading, spacing: .space12) {
                    FolderTile(size: .size44)
                    VStack(alignment: .leading, spacing: .space2) {
                        Text(item.name)
                            .type(.body3(.semibold), style: .primaryOnSurface)
                            .lineLimit(2)
                        if item.hasKnownDate {
                            Text(dateFormat.string(from: item.dateModified))
                                .type(.caption(.regular), style: .secondary)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                GridCellView(item: item, serverURL: serverURL, shouldShowThumbnails: shouldShowThumbnails)
            }
        }
        .padding(.space16)
        .frame(width: Constants.width)
        .background(Color.backgroundSecondary)
    }
}

#Preview("File") {
    FileContextMenuPreview(
        item: FileItem(
            name: SampleName.reportPDF,
            path: SampleName.documents,
            dateModified: .distantPast,
            size: 1,
            kind: "pdf"
        ),
        serverURL: URL(fileURLWithPath: "/"),
        shouldShowThumbnails: false
    )
}

#Preview("Folder") {
    FileContextMenuPreview(
        item: FileItem(
            name: SampleName.photos,
            path: "",
            dateModified: .distantPast,
            size: 0,
            kind: FileItem.directoryKind
        ),
        serverURL: URL(fileURLWithPath: "/"),
        shouldShowThumbnails: false
    )
}
