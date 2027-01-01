import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesPreview
import FilesSettings
import FilesSupport
import Localization
import NXTSwiftUI
import SampleData
import SwiftUI

/// Routes one preview target `FileItem` to its full screen cover. On iPhone and iPad that is the
/// gallery, which pages through every file in the folder, or the text editor while editing. A Mac
/// shows one file at a time by its `PreviewKind` (unsupported screen, player, archive browser, image
/// gallery, document, editor) and steps through the folder with the arrow keys. The share sheet
/// target is view local to `BrowseContentView`, so it's handed back through `onShareTarget`.
struct BrowsePreviewRouter: View {
    let store: StoreOf<BrowseFeature>
    let item: FileItem
    let onShareTarget: (FileItem) -> Void
    /// Reports the file the gallery swiped to, so the cover's `.zoom` source follows the current
    /// page. The editor previews a single file.
    var onGalleryItemChange: (FileItem) -> Void = { _ in }

    #if os(macOS)
        @FocusState private var focusedItemID: String?
    #endif

    var body: some View {
        #if os(macOS)
            // Like Quick Look, the arrow keys step through the folder's files. Each step rebuilds
            // the preview for the new file, so the image gallery starts on it too.
            routed
                .id(item.id)
                .regularKeyFocus($focusedItemID, equals: item.id)
                .onAppear { focusedItemID = item.id }
                .onChange(of: item.id) { focusedItemID = item.id }
                .onKeyPress(.leftArrow) { step(by: -1) }
                .onKeyPress(.rightArrow) { step(by: 1) }
                .environment(\.previewOffline, offlineAction(for: item))
                .environment(\.canExportPreview, store.state.actions(for: item).canExport)
        #else
            routed
                .environment(\.previewOffline, offlineAction(for: item))
                .environment(\.canExportPreview, store.state.actions(for: item).canExport)
                .offlineRemovalAlert(
                    store.offlineRemoval,
                    onConfirm: { store.send(.offline(.offlineRemovalConfirmed), animation: DSMotion.listDiff) },
                    onCancel: { store.send(.offline(.offlineRemovalCancelled)) }
                )
        #endif
    }

    private func offlineAction(for item: FileItem) -> PreviewOfflineAction? {
        // A file on the device, pinned or kept through its folder, can always be taken off.
        let isOn = store.offlineItemIDs.contains(item.id)
        let isPinned = store.offlinePinnedItemIDs.contains(item.id)
        guard isOn || isPinned || store.state.actions(for: item).canKeepOffline else { return nil }
        return PreviewOfflineAction(
            isOn: isOn,
            toggle: { store.send(.offlineToggleButtonTapped(item)) }
        )
    }

    #if os(macOS)
        private func step(by offset: Int) -> KeyPress.Result {
            let files = store.displayedItems.filter { !$0.isDirectory }
            guard let index = files.firstIndex(where: { $0.id == item.id }),
                  files.indices.contains(index + offset) else { return .ignored }
            store.send(.rowButtonTapped(files[index + offset]))
            return .handled
        }
    #endif

    /// The bars' actions on a file, each only when the folder allows it.
    private var actions: FileGalleryActions {
        let allowed = store.state.actions(for: item)
        return FileGalleryActions(
            onShare: allowed.canShare ? { onShareTarget($0) } : nil,
            onRename: allowed.canRename ? { store.send(.renameButtonTapped($0)) } : nil,
            onDownload: allowed.canDownload ? { store.send(.downloadButtonTapped($0)) } : nil,
            offline: { offlineAction(for: $0) },
            onDelete: allowed.canDelete ? { store.send(.deleteButtonTapped($0)) } : nil,
            onInfo: { store.send(.inspector(.infoButtonTapped($0))) },
            onMove: allowed.canMove ? { store.send(.moveButtonTapped($0), animation: DSMotion.listDiff) } : nil,
            onCopy: allowed.canCopy ? { store.send(.copyButtonTapped($0), animation: DSMotion.listDiff) } : nil,
            onEdit: allowed.canEditText ? { store.send(.preview(.previewEditButtonTapped($0))) } : nil
        )
    }

    #if os(macOS)
        /// One of `actions` bound to the file this preview shows.
        private func bound(_ action: ((FileItem) -> Void)?) -> (() -> Void)? {
            action.map { action in { action(item) } }
        }
    #endif

    @ViewBuilder
    private var routed: some View {
        #if os(iOS)
            // Every file opens in the gallery and pages through the folder; only
            // editing a text file (or a file New File just made) shows the editor.
            if let editor = store.scope(state: \.officeEditor, action: \.officeEditor.presented) {
                officeEditor(editor)
            } else if store.shouldShowTextEditor {
                textEditor
            } else {
                FileGalleryView(
                    items: store.state.galleryItems(startingAt: item),
                    initialItem: item,
                    serverURL: store.serverURL,
                    preload: GalleryPreload(itemID: item.id, fileURL: store.previewFileURL, text: store.textContent),
                    actions: actions,
                    chrome: store.gallery,
                    send: { store.send(.preview(.gallery($0))) },
                    onDismiss: { store.send(.previewDismissed) },
                    onCurrentItemChange: onGalleryItemChange
                )
            }
        #else
            macRouted
        #endif
    }

    #if os(macOS)
        @ViewBuilder
        private var macRouted: some View {
            let actions = actions
            if let editor = store.scope(state: \.officeEditor, action: \.officeEditor.presented) {
                officeEditor(editor)
            } else {
                macKindRouted(actions)
            }
        }

        private func previewItemActions(_ actions: FileGalleryActions) -> PreviewItemActions {
            PreviewItemActions(
                share: bound(actions.onShare),
                rename: bound(actions.onRename),
                download: bound(actions.onDownload),
                delete: bound(actions.onDelete)
            )
        }

        @ViewBuilder
        private func macKindRouted(_ actions: FileGalleryActions) -> some View {
            switch store.shouldShowTextEditor ? .text : PreviewKind(item) {
            case .unsupported:
                unsupportedPreview(actions)
            case .media:
                MediaPreview(
                    item: item,
                    serverURL: store.serverURL,
                    onDismiss: { store.send(.previewDismissed) },
                    actions: previewItemActions(actions)
                )
            case .archive:
                EmptyView()
            case .image:
                FileGalleryView(
                    items: store.displayedItems.filter { PreviewKind($0) == .image },
                    initialItem: item,
                    serverURL: store.serverURL,
                    actions: actions,
                    chrome: store.gallery,
                    send: { store.send(.preview(.gallery($0))) },
                    onDismiss: { store.send(.previewDismissed) },
                    onCurrentItemChange: onGalleryItemChange
                )
            case .document:
                FilePreviewContainerView(
                    fileURL: store.previewFileURL,
                    errorMessage: store.previewErrorMessage,
                    onDismiss: { store.send(.previewDismissed) },
                    onShareLink: bound(actions.onShare),
                    onRename: bound(actions.onRename),
                    onDownload: bound(actions.onDownload),
                    onDelete: bound(actions.onDelete),
                    file: item
                )
            case .text:
                textEditor
            }
        }

        private func unsupportedPreview(_ actions: FileGalleryActions) -> some View {
            UnsupportedFilePreviewView(
                item: item,
                systemShare: .remote(item, serverURL: store.serverURL),
                onDismiss: { store.send(.previewDismissed) },
                onShareLink: bound(actions.onShare),
                onRename: bound(actions.onRename),
                onDownload: bound(actions.onDownload),
                onDelete: bound(actions.onDelete)
            )
        }
    #endif

    private func officeEditor(_ editor: StoreOf<OfficeEditorFeature>) -> some View {
        let allowed = store.state.actions(for: item)
        return OfficeEditorView(
            store: editor,
            onShareLink: allowed.canShare ? { onShareTarget(item) } : nil,
            onDownload: allowed.canDownload ? { store.send(.downloadButtonTapped(item)) } : nil,
            onInfo: { store.send(.inspector(.infoButtonTapped(item))) }
        )
    }

    private var textEditor: some View {
        TextFilePreviewView(
            item: item,
            serverURL: store.serverURL,
            fileName: item.name,
            kind: item.kind,
            content: store.textContent,
            load: store.textLoad,
            onSave: { store.send(.preview(.textSaveButtonTapped($0))) },
            onRetry: { store.send(.preview(.textContentRetryButtonTapped)) },
            onDownload: store.state.actions(for: item).canDownload ? { store.send(.downloadButtonTapped(item)) } : nil,
            // Opened from the gallery's Edit, closing goes back to the gallery on this file.
            onDismiss: { store.send(store.isPreviewEditing ? .preview(.previewEditorClosed) : .previewDismissed) },
            state: store.textPreview,
            send: { store.send(.preview(.textPreview($0))) },
            shouldStartEditing: store.newlyCreatedFileID == item.id || store.isPreviewEditing,
            canEdit: store.state.actions(for: item).canEditText
        )
        .dsAlert(isPresented: .shown(store.isTextSaveConflictPresented)) {
            DSAlertSheet(
                icon: .warning,
                title: L10n.TextPreview.conflictTitle(item.name),
                message: store.isVersionsEnabled
                    ? L10n.TextPreview.conflictMessage
                    : L10n.TextPreview.conflictMessageNoVersions,
                confirmTitle: L10n.TextPreview.conflictOverwrite,
                dismissTitle: L10n.EditShare.keepEditing,
                neutralTitle: L10n.TextPreview.conflictReload,
                role: store.isVersionsEnabled ? .reversible : .destructiveEitherWay,
                onConfirm: { store.send(.preview(.textSaveOverwriteButtonTapped)) },
                onNeutral: { store.send(.preview(.textSaveReloadButtonTapped)) },
                onDismiss: { store.send(.preview(.textSaveConflictDismissed)) }
            )
        }
    }
}

#Preview("Text save conflict alert") {
    let item = FileItem(name: SampleName.notesText, path: "Docs", dateModified: .distantPast, size: 12, kind: "txt")
    var state = BrowseFeature.State(
        serverURL: SampleServer.url, directoryPath: "Docs",
        title: "Docs"
    )
    state.preview.previewItem = item
    state.preview.textContent = "Hello"
    state.preview.textPhase = .loaded
    state.preview.textSaveConflict = BrowsePreviewFeature.State.TextSaveConflict(pendingText: "Hello, edited")
    return BrowsePreviewRouter(
        store: Store(initialState: state) { BrowseFeature() },
        item: item,
        onShareTarget: { _ in }
    )
}
