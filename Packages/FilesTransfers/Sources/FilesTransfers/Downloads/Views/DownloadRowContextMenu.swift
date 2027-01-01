import CoreModels
import DesignSystem
import FilesSettings
import FilesSupport
import Localization
import SwiftUI

/// The `…` / long press action menu for one local download, shared by the Downloads list rows
/// and grid cells: system share, rename, delete.
public struct DownloadRowContextMenu: View {
    let download: LocalDownload
    let onRename: () -> Void
    let onDelete: () -> Void

    public init(download: LocalDownload, onRename: @escaping () -> Void, onDelete: @escaping () -> Void) {
        self.download = download
        self.onRename = onRename
        self.onDelete = onDelete
    }

    public var body: some View {
        #if os(macOS)
            let url = download.url
            MacLocalFileMenuItems(perform: MacLocalFileAction.performer { url })
        #elseif os(iOS)
            ShareLink(item: download.url) {
                Label { Text(L10n.Common.share) } icon: { MenuIcon.systemShare.image }
            }
            .tint(.primaryDS)
        #endif
        Button(action: onRename) {
            Label { Text(L10n.Browse.actionRename) } icon: { MenuIcon.rename.image }
        }
        .tint(.primaryDS)
        Divider()
        RemovableMenuButton(
            title: OfflineBulkAction.remove.title,
            icon: OfflineBulkAction.remove.icon,
            isRemoval: true,
            action: onDelete
        )
    }
}

#Preview("Download menu") {
    Menu(SampleName.reportPDF) {
        DownloadRowContextMenu(
            download: LocalDownload(
                url: URL(fileURLWithPath: "/tmp/report.pdf"),
                fileName: SampleName.reportPDF,
                size: 245_000,
                modifiedDate: Date()
            ),
            onRename: {},
            onDelete: {}
        )
    }
    .padding()
}
