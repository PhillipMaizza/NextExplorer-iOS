import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesShareLinks
import FilesSupport
import Localization
import SampleData
import SwiftUI

/// What a file opened on its own (a Favorites search result, a file kept offline) needs to act on
/// it: the rename sheet, the delete confirmation and Create Share Link, plus the file action toasts.
/// The host `BrowseFeature` sets the state; without these its toolbar buttons did nothing.
struct PreviewHostActions: ViewModifier {
    @Dependency(\.date) private var date
    let host: StoreOf<BrowseFeature>
    let onViewShares: () -> Void

    private var renameTarget: Binding<FileItem?> {
        Binding(get: { host.renameSheetItem }, set: {
            if $0 == nil {
                host.send(.renameCancelled)
            }
        })
    }

    private var shareTarget: Binding<FileItem?> {
        Binding(get: { host.shareTarget }, set: { host.send(.shareTargetChanged($0)) })
    }

    private var isConfirmingDelete: Binding<Bool> {
        Binding(
            get: { host.deleteConfirmationItem != nil && BrowseDeleteCopy.isReady(host.deleteImpactCheck) },
            set: { _ in }
        )
    }

    private var isShowingKept: Binding<Bool> {
        Binding(get: { !host.keptDeletes.isEmpty }, set: { _ in })
    }

    private func shareLinkSheet(for item: FileItem) -> some View {
        CreateShareLinkSheet(
            store: Store(
                initialState: CreateShareLinkFeature.State(
                    serverURL: host.serverURL,
                    itemName: item.name,
                    itemPath: item.path,
                    isDirectory: item.isDirectory,
                    isWritable: host.state.isWritable(item),
                    shouldCheckWritability: item.isDirectory || item.path != host.state.directoryPath,
                    now: date.now
                )
            ) {
                CreateShareLinkFeature()
            },
            onViewShares: onViewShares
        )
    }

    func body(content: Content) -> some View {
        content
            .dsSheet(item: renameTarget) { item in
                NameInputSheet(
                    icon: IconKit.rename,
                    title: L10n.Browse.renameTitle,
                    placeholder: L10n.Browse.renameNamePlaceholder,
                    confirmTitle: L10n.Common.save,
                    initialName: item.name,
                    isBusy: host.isPerformingFileAction,
                    onConfirm: { host.send(.renameConfirmed($0)) },
                    onCancel: { host.send(.renameCancelled) }
                )
            }
            .dsAlert(isPresented: isConfirmingDelete) {
                BrowseDeleteCopy.alert(
                    title: BrowseDeleteCopy.title(confirming: host.deleteConfirmationItem),
                    check: host.deleteImpactCheck,
                    onConfirm: { host.send(.delete(.deleteConfirmed(permanent: false))) },
                    onDeletePermanently: { host.send(.delete(.deleteConfirmed(permanent: true))) },
                    onDismiss: { host.send(.delete(.deleteCancelled)) }
                )
            }
            .dsAlert(isPresented: isShowingKept) {
                BrowseDeleteCopy.keptAlert(
                    host.keptDeletes,
                    onDeletePermanently: { host.send(.keptDeletePermanentlyConfirmed) },
                    onDismiss: { host.send(.delete(.keptDeleteDismissed)) }
                )
            }
            .dsSheet(item: shareTarget) { item in shareLinkSheet(for: item) }
            .featureToast(error: host.fileActionErrorMessage)
    }
}

/// The cover a screen opens one file in, without navigating to its folder: the host `BrowseFeature`
/// drives the same preview router Browse uses, and the actions above. With a `zoom` context it grows
/// from the file's thumbnail, as Browse's cover does.
struct PreviewHostCover: ViewModifier {
    @Binding var host: StoreOf<BrowseFeature>?
    var zoom: PreviewZoomContext?
    let onViewShares: () -> Void
    /// The page the gallery shows, so closing it zooms back to that file's row.
    @State private var galleryItemID: String?

    func body(content: Content) -> some View {
        content.fullScreenCover(item: $host, onDismiss: { galleryItemID = nil }) { hostStore in
            if let previewItem = hostStore.previewItem {
                let router = BrowsePreviewRouter(
                    store: hostStore,
                    item: previewItem,
                    onShareTarget: { hostStore.send(.shareTargetChanged($0)) },
                    onGalleryItemChange: { galleryItemID = $0.id }
                )
                Group {
                    if let zoom {
                        ZoomingPreview(sourceID: galleryItemID ?? previewItem.id, context: zoom) { router }
                    } else {
                        router
                    }
                }
                .modifier(PreviewHostActions(
                    host: hostStore,
                    onViewShares: onViewShares
                ))
            }
        }
    }
}

extension BrowseFeature.State {
    /// A host for previewing `item` alone, scoped to the folder holding it, with the cover's content
    /// set for the first frame; `rowButtonTapped` then fetches it (or opens the kept copy offline).
    static func previewHost(for item: FileItem, serverURL: URL, folderTitle: String) -> Self {
        var host = Self(serverURL: serverURL, directoryPath: item.path, title: folderTitle)
        host.preview.previewItem = item
        return host
    }
}

#Preview("Preview host actions") {
    let host = Store(initialState: BrowseFeature.State(
        serverURL: SampleServer.cloudURL,
        directoryPath: "Docs",
        title: "Docs"
    )) { BrowseFeature() } withDependencies: { $0.filesClient = .previewValue }
    return Text(verbatim: SampleName.reportPDF)
        .modifier(PreviewHostActions(host: host, onViewShares: {}))
}
