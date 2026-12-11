import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation

extension BrowseFeature {
    func closeInfo(_ state: inout State) -> Effect<Action> {
        BrowseInspectorFeature().closeInfo(&state.inspectorContext).map(Action.inspector)
    }

    func showSelectionInfo(_ state: inout State) -> Effect<Action> {
        let effect = closeInfo(&state)
        state.infoSource = .selection
        return effect
    }

    func settleSelectionInfo(_ state: inout State) -> Effect<Action> {
        guard state.isInspectorOpen, !state.isSelecting else { return .none }
        let selected = state.selectedItems
        if selected.count > 1 {
            return state.isInfoShowingSelection ? .none : showSelectionInfo(&state)
        }
        if state.isInfoShowingSelection {
            guard let item = selected.first ?? state.folderItem(now: date.now) else { return closeInfo(&state) }
            return loadInfo(&state, item: item)
        }
        guard let item = selected.first, item.id != state.infoItem?.id else { return .none }
        return loadInfo(&state, item: item, settle: Constants.inspectorFollowDelay)
    }

    func loadInfo(_ state: inout State, item: FileItem, settle: Duration? = nil) -> Effect<Action> {
        BrowseInspectorFeature().loadInfo(&state.inspectorContext, item: item, settle: settle).map(Action.inspector)
    }

    func openPreview(_ state: inout State, item: FileItem) -> Effect<Action> {
        BrowsePreviewFeature().openPreview(&state.previewContext, item: item).map(Action.preview)
    }

    func openGoogleDocsPointer(_ state: State, item: FileItem) -> Effect<Action> {
        BrowsePreviewFeature().openGoogleDocsPointer(state.previewContext, item: item).map(Action.preview)
    }

    func closePreview(_ state: inout State) -> Effect<Action> {
        BrowsePreviewFeature().close(&state.previewContext).map(Action.preview)
    }

    func resetPreviewChrome(_ state: inout State) {
        BrowsePreviewFeature().resetChrome(&state.previewContext)
    }
}

extension BrowseFeature.State {
    /// The cover shows the text editor instead of the gallery: a file New File just made, a Google
    /// Drive stub whose link could not be read, or a text file the gallery's Edit handed over.
    var shouldShowTextEditor: Bool {
        guard let item = previewItem else { return false }
        return isPreviewEditing || newlyCreatedFileID == item.id || item.isGoogleDocsPointer
    }

    /// Whether the open preview is the gallery, which deletes in place and stays open on the
    /// neighbour. iPhone and iPad page through every file; the Mac steps with the arrow keys and
    /// pages only its images.
    var isPreviewInGallery: Bool {
        guard let item = previewItem, !shouldShowTextEditor else { return false }
        #if os(iOS)
            return true
        #else
            return PreviewKind(item) == .image
        #endif
    }

    var hasOpenOfficeEditor: Bool {
        officeEditor.map { !$0.isClosing } ?? false
    }

    func canOpenInOfficeEditor(_ item: FileItem) -> Bool {
        shouldOpenOfficeInEditor && item.isOfficeDocument && officeExtensions.contains(item.kind.lowercased())
    }

    mutating func adoptServerFeatures(_ features: ServerFeatures) {
        isPersonalSpaceEnabled = features.isPersonalEnabled
        isTrashAvailable = features.trash != nil
        isUserVolumesEnabled = features.isUserVolumesEnabled
        isVersionsEnabled = features.isVersionsEnabled
        officeExtensions = features.officeExtensions
        archiveExtensions = features.archiveExtensions ?? []
    }

    func canExtractOnServer(_ item: FileItem) -> Bool {
        archiveExtensions.contains(item.kind.lowercased())
    }

    func canExtract(_ item: FileItem) -> Bool {
        canExtractOnServer(item) || item.isZip
    }

    func isWritable(_ item: FileItem) -> Bool {
        access?.canWrite == true && item.readOnly == nil
    }

    /// Whether the cover has what it needs to present: the gallery opens at once, but the file
    /// tapped as a document or text waits for its first fetch so the cover zooms in on content.
    var isPreviewContentReady: Bool {
        guard let item = previewItem else { return false }
        if isPreviewEditing || officeEditor != nil {
            return true
        }
        switch PreviewKind(item) {
        case .unsupported, .media, .archive, .image:
            return true
        case .document:
            return previewFileURL != nil || previewErrorMessage != nil
        case .text:
            return textContent != nil || textEditorErrorMessage != nil
        }
    }

    /// The files the gallery swipes through, in list order: every file shown except Google Drive
    /// stubs, which open their linked document instead. A file opened on its own (Favorites, the
    /// Offline tab) has no listing loaded here, and a search hit may sit in another folder, so both
    /// page alone. Once a listing is loaded it is the truth: a deleted file leaves it, so the
    /// gallery moves on or closes.
    func galleryItems(startingAt item: FileItem) -> [FileItem] {
        guard phase != .idle, !isPreviewOutsideListing else { return [item] }
        return Array(displayedItems.filter { !$0.isDirectory && !$0.isGoogleDocsPointer })
    }

    var archivePeekID: String? {
        isArchivePeek ? previewItem?.id : nil
    }

    var isArchivePeek: Bool {
        #if os(macOS)
            guard let item = previewItem else { return false }
            return PreviewKind(item) == .archive || canExtractOnServer(item)
        #elseif os(iOS)
            false
        #endif
    }
}
