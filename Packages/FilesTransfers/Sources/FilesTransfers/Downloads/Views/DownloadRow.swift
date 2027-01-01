import CoreModels
import DesignSystem
import FilesSettings
import FilesSupport
import Localization
import SwiftUI

/// One local download in the Downloads list, built on the shared `SelectableListRow` shell. Tap
/// toggles selection while selecting, otherwise hands back through `onPreview` so the host drives
/// the `.zoom` cover; delete / rename / share hang off the trailing swipe and the shared menu.
public struct DownloadListRow: View {
    let download: LocalDownload
    let zoom: PreviewZoomContext
    let isSortedByDate: Bool
    let isFirst: Bool
    let isLast: Bool
    let isSelecting: Bool
    let isSelected: Bool
    let onToggleSelection: () -> Void
    let onPreview: () -> Void
    let onDelete: () -> Void
    let onRename: () -> Void

    public init(
        download: LocalDownload,
        zoom: PreviewZoomContext,
        isSortedByDate: Bool = false,
        isFirst: Bool,
        isLast: Bool,
        isSelecting: Bool,
        isSelected: Bool,
        onToggleSelection: @escaping () -> Void,
        onPreview: @escaping () -> Void,
        onDelete: @escaping () -> Void,
        onRename: @escaping () -> Void
    ) {
        self.download = download
        self.zoom = zoom
        self.isSortedByDate = isSortedByDate
        self.isFirst = isFirst
        self.isLast = isLast
        self.isSelecting = isSelecting
        self.isSelected = isSelected
        self.onToggleSelection = onToggleSelection
        self.onPreview = onPreview
        self.onDelete = onDelete
        self.onRename = onRename
    }

    private var subtitle: String {
        let size = FileSizeFormat.string(download.size)
        guard isSortedByDate else { return size }
        let added = download.modifiedDate.formatted(date: .abbreviated, time: .omitted)
        return size + InspectorMetrics.separator + L10n.Offline.added(added)
    }

    public var body: some View {
        SelectableListRow(
            selectionID: OfflineTabSweepID.download(download.id),
            isSelecting: isSelecting,
            isSelected: isSelected,
            isFirst: isFirst,
            isLast: isLast,
            onTap: isSelecting ? onToggleSelection : onPreview
        ) {
            FileRowView(
                name: download.fileName,
                isDirectory: false,
                subtitle: subtitle,
                kind: (download.fileName as NSString).pathExtension,
                matchedSource: zoom.source(for: download.id),
                shouldWrapText: true
            )
        } trailingSwipe: {
            if !isSelecting {
                // No `role: .destructive`; a destructive role swipe button makes `List`
                // collapse the row itself the moment it's tapped, before the confirmation
                // alert is answered. On Cancel the row is already gone, and the next data
                // update crashes the collection view with a section count mismatch.
                Button(action: onDelete) {
                    OfflineBulkAction.remove.icon
                }
                .tint(.negative)
                .accessibilityLabel(L10n.Downloads.removeNamed(download.fileName))
                Button(action: onRename) {
                    IconKit.rename
                }
                .tint(.positive)
                .accessibilityLabel(L10n.Browse.actionRename)
                // The plain system share sheet: local downloads have no server side
                // sharing semantics to worry about, unlike Browse's items.
                ShareLink(item: download.url) {
                    IconKit.share
                }
                .tint(.accent)
                .accessibilityLabel(L10n.Downloads.shareNamed(download.fileName))
            }
        } contextMenu: {
            if !isSelecting {
                DownloadRowContextMenu(download: download, onRename: onRename, onDelete: onDelete)
            }
        }
    }
}

public struct DownloadGridCell: View {
    let download: LocalDownload
    let zoom: PreviewZoomContext
    let isSelecting: Bool
    let isSelected: Bool
    let onToggleSelection: () -> Void
    let onPreview: () -> Void
    let onDelete: () -> Void
    let onRename: () -> Void

    public init(
        download: LocalDownload,
        zoom: PreviewZoomContext,
        isSelecting: Bool,
        isSelected: Bool,
        onToggleSelection: @escaping () -> Void,
        onPreview: @escaping () -> Void,
        onDelete: @escaping () -> Void,
        onRename: @escaping () -> Void
    ) {
        self.download = download
        self.zoom = zoom
        self.isSelecting = isSelecting
        self.isSelected = isSelected
        self.onToggleSelection = onToggleSelection
        self.onPreview = onPreview
        self.onDelete = onDelete
        self.onRename = onRename
    }

    public var body: some View {
        SelectableGridCell(
            selectionID: OfflineTabSweepID.download(download.id),
            isSelecting: isSelecting,
            isSelected: isSelected,
            onTap: isSelecting ? onToggleSelection : onPreview
        ) {
            GridCellView(
                name: download.fileName,
                isDirectory: false,
                kind: (download.fileName as NSString).pathExtension,
                size: download.size,
                matchedSource: zoom.source(for: download.id)
            )
        } contextMenu: {
            if !isSelecting {
                DownloadRowContextMenu(download: download, onRename: onRename, onDelete: onDelete)
            }
        }
    }
}

private extension LocalDownload {
    static var preview: LocalDownload {
        LocalDownload(
            url: URL(fileURLWithPath: "/tmp/Documents/Downloads/report.pdf"),
            fileName: SampleName.reportPDF,
            size: 245_000,
            modifiedDate: Date()
        )
    }
}

#Preview("List row") {
    DownloadRowPreview { zoom in
        DSGroupedList {
            DownloadListRow(
                download: .preview,
                zoom: zoom,
                isFirst: true,
                isLast: true,
                isSelecting: false,
                isSelected: false,
                onToggleSelection: {},
                onPreview: {},
                onDelete: {},
                onRename: {}
            )
        }
        .listStyle(.insetGrouped)
    }
}

#Preview("Grid cell") {
    DownloadRowPreview { zoom in
        DownloadGridCell(
            download: .preview,
            zoom: zoom,
            isSelecting: false,
            isSelected: false,
            onToggleSelection: {},
            onPreview: {},
            onDelete: {},
            onRename: {}
        )
        .frame(width: 120)
        .padding()
    }
}

/// Supplies a zoom context to a preview body (a `@Namespace` can't be declared at file scope).
private struct DownloadRowPreview<Content: View>: View {
    @Namespace private var namespace
    @State private var visibility = PreviewSourceVisibility()
    @ViewBuilder let content: (PreviewZoomContext) -> Content
    var body: some View {
        content(PreviewZoomContext(namespace: namespace, visibility: visibility))
    }
}
