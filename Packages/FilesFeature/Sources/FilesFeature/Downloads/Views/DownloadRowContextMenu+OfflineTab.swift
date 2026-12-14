import ComposableArchitecture
import FilesSettings
import FilesTransfers

extension StoreOf<OfflineTabFeature> {
    func contextMenu(for download: LocalDownload) -> DownloadRowContextMenu {
        DownloadRowContextMenu(
            download: download,
            onRename: { self.send(.savedFile(.renameButtonTapped(download))) },
            onDelete: { self.send(.savedFile(.deleteButtonTapped(download))) }
        )
    }
}
