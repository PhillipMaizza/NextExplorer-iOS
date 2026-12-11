import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation

@Reducer
public struct BrowsePreviewFeature {
    public struct State: Equatable {
        var previewItem: FileItem?
        var previewTraits: BrowseFeature.State.PreviewTraits = []
        var previewFileURL: URL?
        var previewPhase: DataPhase = .idle
        var textContent: String?
        var textPhase: DataPhase = .idle
        var savingTexts: [String: String] = [:]
        var textSaveConflict: BrowseFeature.State.TextSaveConflict?
        var textSaveError: String?
        var textPreview = TextPreviewState()
        var gallery = GalleryChrome()
        var newlyCreatedFileID: FileItem.ID?
        var serverURL: URL
        var directoryPath: String
        var canEditText = false
    }

    public enum Action: Equatable, Sendable {
        case previewWithoutEditorTapped(FileItem)
        case previewEditTapped(FileItem)
        case previewEditorClosed
        case previewFileResponse(Result<URL, FilesClientError>)
        case textContentResponse(Result<String, FilesClientError>)
        case openInBrowserTapped(FileItem)
        case googleDocsPointerResponse(item: FileItem, Result<URL, FilesClientError>)
        case textSaveTapped(String)
        case textContentRetryTapped
        case textSaveResponse(path: String, result: Result<String, FilesClientError>)
        case textSaveOverwriteTapped
        case textSaveReloadTapped
        case textSaveConflictDismissed
        case textPreview(TextPreviewAction)
        case gallery(GalleryAction)
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case dismissRequested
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
        state.textPhase = .idle
        state.textSaveError = nil
        state.textSaveConflict = nil
        resetChrome(&state)
        return .merge(.cancel(id: state.cancelID(.preview)), .cancel(id: state.cancelID(.googleDocsPointer)))
    }

    func resetChrome(_ state: inout State) {
        state.textPreview = TextPreviewState()
        state.gallery = GalleryChrome()
    }

    func openPreview(_ state: inout State, item: FileItem) -> Effect<Action> {
        switch PreviewKind(item) {
        case .unsupported, .archive, .media, .image:
            .none
        case .document:
            loadPreview(&state, item: item)
        case .text:
            loadTextContent(&state, item: item)
        }
    }

    /// Only reached for non streamable items: `rowTapped` already set `state.previewItem`
    /// and skipped this for video/audio, which play live instead of downloading.
    func loadPreview(_ state: inout State, item: FileItem) -> Effect<Action> {
        state.previewFileURL = nil
        state.previewPhase = .loading
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            try await send(.previewFileResponse(apiResult { try await filesClient.previewDocument(serverURL, item) }))
        }
        .cancellable(id: state.cancelID(.preview), cancelInFlight: true)
    }

    func loadTextContent(_ state: inout State, item: FileItem) -> Effect<Action> {
        state.textContent = nil
        state.textSaveError = nil
        state.textSaveConflict = nil
        state.textPhase = .loading
        let serverURL = state.serverURL
        let filesClient = filesClient
        let path = item.id
        return .run { send in
            try await send(.textContentResponse(apiResult { try await filesClient.fetchTextContent(serverURL, path) }))
        }
        .cancellable(id: state.cancelID(.preview), cancelInFlight: true)
    }

    /// Fetches a Google Drive stub file, reads the link out of its JSON, and hands it to the
    /// system to open (the Google app or the browser). No preview state is touched unless the
    /// fetch fails, in which case `googleDocsPointerResponse` falls back to the text viewer.
    func openGoogleDocsPointer(_ state: State, item: FileItem) -> Effect<Action> {
        let serverURL = state.serverURL
        let filesClient = filesClient
        let path = item.id
        return .run { send in
            try await send(.googleDocsPointerResponse(item: item, apiResult {
                let contents = try await filesClient.fetchTextContent(serverURL, path)
                guard let url = GoogleDocsPointer.targetURL(fromContents: contents) else {
                    throw FilesClientError.decoding("Google Drive stub has no link")
                }
                return url
            }))
        }
        .cancellable(id: state.cancelID(.googleDocsPointer), cancelInFlight: true)
    }

    func confirmTextSave(_ state: inout State, newContent: String) -> Effect<Action> {
        guard let item = state.previewItem, state.savingTexts[item.id] == nil else { return .none }
        if state.textSaveConflict != nil {
            state.textSaveConflict = BrowseFeature.State.TextSaveConflict(pendingText: newContent)
            return .none
        }
        state.savingTexts[item.id] = newContent
        state.textSaveError = nil
        let serverURL = state.serverURL
        let filesClient = filesClient
        let path = item.id
        // Never cancelled: once the PUT is sent the server may apply it, so dropping the answer would
        // leave the save state unresolved. Closing or switching the preview only stops showing it.
        return .run { send in
            try await send(.textSaveResponse(path: path, result: apiResult {
                try await filesClient.saveTextContent(serverURL, path, newContent)
                return newContent
            }))
        }
    }

    func reducePreview(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .previewWithoutEditorTapped(item):
            state.previewItem = item
            state.previewTraits.set(.editing, to: false)
            return openPreview(&state, item: item)

        case let .previewEditTapped(item):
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
            return reduceText(&state, action)
        }
    }

    func reduceText(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .textContentResponse(.success(content)):
            state.textPhase = .loaded
            state.textContent = content
            return .none

        case let .textContentResponse(.failure(error)):
            state.textPhase = .failed(error.userMessage)
            return .none

        case let .openInBrowserTapped(item):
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

        case .textContentRetryTapped, .textSaveReloadTapped:
            guard let item = state.previewItem else { return .none }
            return loadTextContent(&state, item: item)

        case let .textSaveTapped(newContent):
            guard state.previewItem != nil, state.canEditText else { return .none }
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
        case let .textSaveResponse(path, .success(savedContent)):
            let isStillOpen = path == state.previewItem?.id
            state.savingTexts[path] = nil
            let now = date.now
            let size = Int64(savedContent.utf8.count)
            if isStillOpen {
                state.textContent = savedContent
                state.previewItem = state.previewItem?.changing(dateModified: now, size: size)
            }
            let saved = Effect<Action>.send(.delegate(.saved(path: path, dateModified: now, size: size)))
            return .concatenate(saved, followSave(&state, path: path, didSave: true))

        case let .textSaveResponse(path, .failure(error)):
            let isStillOpen = path == state.previewItem?.id
            let pendingText = state.savingTexts.removeValue(forKey: path)
            if isStillOpen, error == .changedOnServer {
                state.textSaveConflict = pendingText.map { BrowseFeature.State.TextSaveConflict(pendingText: $0) }
                state.textSaveError = error.userMessage
            } else if isStillOpen {
                state.textSaveError = error.userMessage
            } else {
                return .send(.delegate(.saveFailed(error.userMessage)))
            }
            return followSave(&state, path: path, didSave: false)

        case .textSaveOverwriteTapped:
            guard let content = state.textSaveConflict?.pendingText else { return .none }
            state.textSaveConflict = nil
            state.textSaveError = nil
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
            return .send(.textSaveTapped(text))

        case .discardAndClose:
            state.textPreview.closeFlow = .idle
            return closeTextEditor(state)

        case .closeCancelled:
            state.textPreview.closeFlow = .idle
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
        case let .playTapped(id):
            state.gallery.playingItemID = id
            state.gallery.controls = .shown
        case .playbackStopped:
            state.gallery.playingItemID = nil
        case let .itemOpened(item):
            state.gallery.openedItem = item
        }
    }
}

extension BrowsePreviewFeature.State {
    func cancelID(_ id: BrowseFeature.CancelID) -> BrowseFeature.ScreenCancelID {
        BrowseFeature.ScreenCancelID(directoryPath: directoryPath, id: id)
    }
}

extension BrowseFeature.State {
    var previewContext: BrowsePreviewFeature.State {
        get {
            BrowsePreviewFeature.State(
                previewItem: previewItem,
                previewTraits: previewTraits,
                previewFileURL: previewFileURL,
                previewPhase: previewPhase,
                textContent: textContent,
                textPhase: textPhase,
                savingTexts: savingTexts,
                textSaveConflict: textSaveConflict,
                textSaveError: textSaveError,
                textPreview: textPreview,
                gallery: gallery,
                newlyCreatedFileID: newlyCreatedFileID,
                serverURL: serverURL,
                directoryPath: directoryPath,
                canEditText: previewItem.map { actions(for: $0).canEditText } ?? false
            )
        }
        set {
            previewItem = newValue.previewItem
            previewTraits = newValue.previewTraits
            previewFileURL = newValue.previewFileURL
            previewPhase = newValue.previewPhase
            textContent = newValue.textContent
            textPhase = newValue.textPhase
            savingTexts = newValue.savingTexts
            textSaveConflict = newValue.textSaveConflict
            textSaveError = newValue.textSaveError
            textPreview = newValue.textPreview
            gallery = newValue.gallery
            newlyCreatedFileID = newValue.newlyCreatedFileID
        }
    }
}
