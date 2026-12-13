import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSettings
import FilesSupport
import Localization
import SwiftUI

/// The `…` / long press action menu for one local download, shared by the Downloads list rows
/// and grid cells: system share, rename, delete.
struct DownloadRowContextMenu: View {
    let download: LocalDownload
    let onRename: () -> Void
    let onDelete: () -> Void

    var body: some View {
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
        Button(role: .destructive, action: onDelete) {
            Label { Text(L10n.Common.delete) } icon: { MenuIcon.delete.image }
        }
    }
}

extension StoreOf<OfflineTabFeature> {
    func contextMenu(for download: LocalDownload) -> DownloadRowContextMenu {
        DownloadRowContextMenu(
            download: download,
            onRename: { self.send(.savedFile(.renameButtonTapped(download))) },
            onDelete: { self.send(.savedFile(.deleteButtonTapped(download))) }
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
