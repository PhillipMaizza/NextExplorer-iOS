import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesPreview
import FilesSettings
import FilesSupport
import Localization
import SwiftUI

private struct DownloadRenameSheet: ViewModifier {
    let store: StoreOf<OfflineTabFeature>
    @AppStorage(AppStorageKeys.showExtensionWhenRenaming) private var shouldShowExtensionWhenRenaming = false

    func body(content: Content) -> some View {
        @Bindable var saved = store.scope(state: \.savedFile, action: \.savedFile)
        return content
            .dsSheet(item: $saved.renameItem) { item in
                let naming = RenameNaming(
                    name: item.fileName,
                    isDirectory: false,
                    showsExtension: shouldShowExtensionWhenRenaming
                )
                return NameInputSheet(
                    icon: IconKit.rename,
                    title: L10n.Browse.renameTitle,
                    label: L10n.Browse.renameLabel,
                    confirmTitle: L10n.Common.save,
                    initialName: naming.initialName,
                    isBusy: false,
                    serverError: saved.renameError,
                    onConfirm: { saved.send(.renameConfirmed(naming.saved($0))) },
                    onCancel: { saved.send(.renameCancelled) }
                )
            }
    }
}

private struct PinnedRenameSheet: ViewModifier {
    let store: StoreOf<OfflineTabFeature>
    @AppStorage(AppStorageKeys.showExtensionWhenRenaming) private var shouldShowExtensionWhenRenaming = false

    func body(content: Content) -> some View {
        @Bindable var rename = store.scope(state: \.pinnedRename, action: \.pinnedRename)
        return content
            .dsSheet(item: $rename.target) { root in
                let name = (root.path as NSString).lastPathComponent
                let naming = RenameNaming(
                    name: name,
                    isDirectory: root.isDirectory,
                    showsExtension: shouldShowExtensionWhenRenaming
                )
                return NameInputSheet(
                    icon: IconKit.rename,
                    title: L10n.Browse.renameTitle,
                    label: L10n.Browse.renameLabel,
                    confirmTitle: L10n.Common.save,
                    initialName: naming.initialName,
                    isBusy: rename.phase == .loading,
                    serverError: rename.phase.errorMessage,
                    hint: L10n.Offline.renameOnServerHint,
                    onConfirm: { rename.send(.renameConfirmed(naming.saved($0))) },
                    onCancel: { rename.send(.renameCancelled) }
                )
            }
    }
}

private struct OfflinePreviewHostCover: ViewModifier {
    @Bindable var store: StoreOf<OfflineTabFeature>
    let zoom: PreviewZoomContext

    func body(content: Content) -> some View {
        content.modifier(PreviewHostCover(
            host: $store.scope(state: \.previewCover.host, action: \.previewCover.host),
            zoom: zoom,
            onViewShares: { store.send(.previewCover(.viewSharesButtonTapped)) }
        ))
    }
}

struct SavedFilePreviewCover: ViewModifier {
    @Bindable var store: StoreOf<SavedFileActionsFeature>
    let zoom: PreviewZoomContext

    func body(content: Content) -> some View {
        content.fullScreenCover(item: $store.previewedDownload) { download in
            ZoomingPreview(sourceID: download.id, context: zoom) {
                FilePreviewContainerView(
                    fileURL: download.url,
                    errorMessage: nil,
                    onDismiss: { store.send(.previewDismissed) },
                    onRename: { store.send(.renameButtonTapped(download)) },
                    onDelete: { store.send(.deleteButtonTapped(download)) }
                )
            }
        }
    }
}

extension View {
    func downloadRenameSheet(store: StoreOf<OfflineTabFeature>) -> some View {
        modifier(DownloadRenameSheet(store: store))
    }

    func downloadSavedFileSheets(store: StoreOf<OfflineTabFeature>, zoom: PreviewZoomContext) -> some View {
        downloadRenameSheet(store: store)
            .modifier(PinnedRenameSheet(store: store))
            .offlineInfoSheet(store: store.scope(state: \.info, action: \.info))
            .modifier(OfflinePreviewHostCover(store: store, zoom: zoom))
            .modifier(SavedFilePreviewCover(store: store.scope(state: \.savedFile, action: \.savedFile), zoom: zoom))
    }
}

#Preview("Rename") {
    var state = OfflineTabFeature.State()
    state.savedFile.renameItem = LocalDownload(
        url: URL(fileURLWithPath: "/tmp/report.pdf"),
        fileName: SampleName.reportPDF,
        size: 1_200_000,
        modifiedDate: Date()
    )
    return Color.clear.downloadRenameSheet(store: Store(initialState: state) { OfflineTabFeature() })
}
