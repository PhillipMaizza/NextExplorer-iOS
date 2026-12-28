import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import Foundation
import NXTFoundation

@Reducer
public struct BrowsePreviewFeature {
    public struct State: Equatable, Sendable {
        public var previewItem: FileItem?
        public internal(set) var previewTraits: PreviewTraits = []
        public internal(set) var previewFileURL: URL?
        public internal(set) var previewPhase: DataPhase = .idle
        public var textContent: String?
        var textETag: String?
        public var textPhase: DataPhase = .idle
        public internal(set) var savingTexts: [String: String] = [:]
        public var textSaveConflict: TextSaveConflict?
        public internal(set) var textSaveError: String?
        public internal(set) var textPreview = TextPreviewState()
        public internal(set) var gallery = GalleryChrome()
        public internal(set) var newlyCreatedFileID: FileItem.ID?
        let serverURL: URL
        let directoryPath: String

        public init(serverURL: URL, directoryPath: String) {
            self.serverURL = serverURL
            self.directoryPath = directoryPath
        }
    }

    enum CancelID: Hashable {
        case preview(directoryPath: String)
        case googleDocsPointer(directoryPath: String)
    }

    public enum Action: Equatable, Sendable {
        case opened(FileItem)
        case shownInOfficeEditor(FileItem)
        case googleDocsPointerButtonTapped(FileItem)
        case reloadRequested
        case dismissed
        case chromeReset
        case itemRenamed(from: FileItem.ID, to: FileItem)
        case fileCreated(FileItem.ID)
        case outsideListingMarked
        case textSaveConfirmed(String)
        case previewWithoutEditorButtonTapped(FileItem)
        case previewEditButtonTapped(FileItem)
        case previewEditorClosed
        case previewFileResponse(Result<URL, FilesClientError>)
        case textContentResponse(Result<EditorText, FilesClientError>)
        case openInBrowserButtonTapped(FileItem)
        case googleDocsPointerResponse(item: FileItem, Result<URL, FilesClientError>)
        case textSaveButtonTapped(String)
        case textContentRetryButtonTapped
        case textSaveResponse(path: String, result: Result<EditorText, FilesClientError>)
        case textSaveOverwriteButtonTapped
        case textSaveReloadButtonTapped
        case textSaveConflictDismissed
        case textPreview(TextPreviewAction)
        case gallery(GalleryAction)
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case dismissRequested
            case closed
            case saveRequested(String)
            case saved(path: String, dateModified: Date, size: Int64)
            case saveFailed(String)
        }
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.date) var date
    @Dependency(\.openURL) var openURL

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce(reducePreview)
    }

    func close(_ state: inout State) -> Effect<Action> {
        state.newlyCreatedFileID = nil
        state.previewItem = nil
        state.previewTraits = []
        state.previewFileURL = nil
        state.previewPhase = .idle
        state.textContent = nil
        state.textETag = nil
        state.textPhase = .idle
        state.textSaveError = nil
        state.textSaveConflict = nil
        resetChrome(&state)
        return .merge(
            .cancel(id: CancelID.preview(directoryPath: state.directoryPath)),
            .cancel(id: CancelID.googleDocsPointer(directoryPath: state.directoryPath))
        )
    }

    func resetChrome(_ state: inout State) {
        state.textPreview = TextPreviewState()
        state.gallery = GalleryChrome()
    }

    func confirmTextSave(_ state: inout State, newContent: String) -> Effect<Action> {
        guard let item = state.previewItem, state.savingTexts[item.id] == nil else { return .none }
        if state.textSaveConflict != nil {
            state.textSaveConflict = State.TextSaveConflict(pendingText: newContent)
            return .none
        }
        state.savingTexts[item.id] = newContent
        state.textSaveError = nil
        let serverURL = state.serverURL
        let filesClient = filesClient
        let path = item.id
        let text = EditorText(newContent, etag: state.textETag)
        // Never cancelled: once the PUT is sent the server may apply it, so dropping the answer would
        // leave the save state unresolved. Closing or switching the preview only stops showing it.
        return .run { send in
            try await send(.textSaveResponse(path: path, result: apiResult {
                try await filesClient.saveTextContent(serverURL, path, text)
            }))
        }
    }

    func reducePreview(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .previewWithoutEditorButtonTapped(item):
            state.previewItem = item
            state.previewTraits.set(.editing, to: false)
            return openPreview(&state, item: item)

        case let .previewEditButtonTapped(item):
            // The gallery swiped to this file, so it becomes the preview; a fresh read so the
            // edit starts from what the server holds now.
            state.previewItem = item
            state.previewTraits.set(.editing, to: true)
            state.previewFileURL = nil
            state.previewPhase = .idle
            let load = loadTextContent(&state, item: item)
            resetChrome(&state)
            return load

        case .previewEditorClosed:
            // Back to the gallery on the same file. The text stays: the gallery page shows it
            // without asking again, including what a save just wrote.
            state.previewTraits.set(.editing, to: false)
            state.textPreview.draft = nil
            state.textSaveError = nil
            state.textSaveConflict = nil
            resetChrome(&state)
            return .none

        case let .previewFileResponse(.success(fileURL)):
            state.previewPhase = .loaded
            state.previewFileURL = fileURL
            return .none

        case let .previewFileResponse(.failure(error)):
            state.previewPhase = .failed(error.userMessage)
            return .none

        default:
            return reduceOpening(&state, action)
        }
    }

    func reduceText(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .textContentResponse(.success(text)):
            state.textPhase = .loaded
            state.textContent = text.content
            state.textETag = text.etag
            state.textPreview.draft = nil
            return .none

        case let .textContentResponse(.failure(error)):
            state.textPhase = .failed(error.userMessage)
            return .none

        case let .openInBrowserButtonTapped(item):
            guard item.isHTML,
                  let url = FilesClient.rawFileURL(serverURL: state.serverURL, item: item) else { return .none }
            return .run { [openURL] _ in await openURL(url) }

        case let .googleDocsPointerResponse(item, result):
            switch result {
            case let .success(url):
                return .run { [openURL] _ in await openURL(url) }
            case .failure:
                // Couldn't read the stub or it had no usable link: fall back to showing
                // it in the text viewer rather than leaving the tap dead.
                state.previewItem = item
                return loadTextContent(&state, item: item)
            }

        case .textContentRetryButtonTapped, .textSaveReloadButtonTapped:
            guard let item = state.previewItem else { return .none }
            return loadTextContent(&state, item: item)

        case let .textSaveButtonTapped(newContent):
            guard state.previewItem != nil else { return .none }
            return .send(.delegate(.saveRequested(newContent)))

        case let .textSaveConfirmed(newContent):
            return confirmTextSave(&state, newContent: newContent)

        case .textSaveConflictDismissed:
            state.textSaveConflict?.phase = .dismissed
            state.textSaveError = nil
            return .none

        default:
            return reduceTextSave(&state, action)
        }
    }

    func reduceTextSave(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .textSaveResponse(path, .success(saved)):
            state.savingTexts[path] = nil
            FileUndoEntry.forgetCreation(of: path)
            let now = date.now
            let size = Int64(saved.content.utf8.count)
            if path == state.previewItem?.id {
                state.textContent = saved.content
                state.textETag = saved.etag
                state.textPreview.draft = nil
                state.previewItem = state.previewItem?.changing(dateModified: now, size: size)
            }
            let announce = Effect<Action>.send(.delegate(.saved(path: path, dateModified: now, size: size)))
            return .concatenate(announce, followSave(&state, path: path, didSave: true))

        case let .textSaveResponse(path, .failure(error)):
            let isStillOpen = path == state.previewItem?.id
            let pendingText = state.savingTexts.removeValue(forKey: path)
            if isStillOpen, error == .changedOnServer {
                state.textSaveConflict = pendingText.map { State.TextSaveConflict(pendingText: $0) }
                state.textSaveError = error.userMessage
            } else if isStillOpen {
                state.textSaveError = error.userMessage
            } else {
                return .send(.delegate(.saveFailed(error.userMessage)))
            }
            return followSave(&state, path: path, didSave: false)

        case .textSaveOverwriteButtonTapped:
            guard let content = state.textSaveConflict?.pendingText else { return .none }
            state.textSaveConflict = nil
            state.textSaveError = nil
            state.textETag = nil
            return confirmTextSave(&state, newContent: content)

        case let .textPreview(chrome):
            return reduceTextPreview(&state, chrome)

        case let .gallery(chrome):
            reduceGallery(&state, chrome)
            return .none

        default:
            return .none
        }
    }

    private func followSave(_ state: inout State, path: String, didSave: Bool) -> Effect<Action> {
        guard path == state.previewItem?.id else { return .none }
        let isClosing = state.textPreview.closeFlow == .savingThenClosing
        state.textPreview.closeFlow = .idle
        guard didSave else { return .none }
        state.textPreview.notice = .saved
        return isClosing ? closeTextEditor(state) : .none
    }

    private func reduceTextPreview(_ state: inout State, _ action: TextPreviewAction) -> Effect<Action> {
        switch action {
        case .closeRequested:
            state.textPreview.closeFlow = .confirming
            return .none

        case let .saveAndClose(text):
            state.textPreview.closeFlow = .savingThenClosing
            return .send(.textSaveButtonTapped(text))

        case .discardAndClose:
            state.textPreview.closeFlow = .idle
            state.textPreview.draft = nil
            return closeTextEditor(state)

        case .closeCancelled:
            state.textPreview.closeFlow = .idle
            return .none

        case .closeAlertDismissed:
            if state.textPreview.closeFlow == .confirming {
                state.textPreview.closeFlow = .idle
            }
            return .none

        case let .draftEdited(text):
            state.textPreview.draft = text
            return .none

        case .noticeDismissed:
            state.textPreview.notice = .hidden
            return .none
        }
    }

    private func closeTextEditor(_ state: State) -> Effect<Action> {
        .send(state.previewTraits.contains(.editing) ? .previewEditorClosed : .delegate(.dismissRequested))
    }

    private func reduceGallery(_ state: inout State, _ action: GalleryAction) {
        switch action {
        case let .appeared(item):
            if state.gallery.playingItemID == nil, PreviewKind(item) == .media {
                state.gallery.playingItemID = item.id
            }
        case .controlsToggled:
            state.gallery.controls = state.gallery.controls.toggled
        case .controlsRevealed:
            state.gallery.controls = .shown
        case let .playButtonTapped(id):
            state.gallery.playingItemID = id
            state.gallery.controls = .shown
        case .playbackStopped:
            state.gallery.playingItemID = nil
        case let .itemOpened(item):
            state.gallery.openedItem = item
        }
    }
}
