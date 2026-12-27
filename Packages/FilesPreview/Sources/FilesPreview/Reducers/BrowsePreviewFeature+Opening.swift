import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import Foundation
import NXTFoundation

extension BrowsePreviewFeature {
    func reduceOpening(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .opened(item):
            state.previewItem = item
            state.previewTraits.set(.editing, to: false)
            return openPreview(&state, item: item)

        case let .shownInOfficeEditor(item):
            state.previewItem = item
            state.previewTraits.set(.editing, to: false)
            return .none

        case let .googleDocsPointerButtonTapped(item):
            return openGoogleDocsPointer(state, item: item)

        case .reloadRequested:
            guard let item = state.previewItem else { return .none }
            return openPreview(&state, item: item)

        case .dismissed:
            return .merge(close(&state), .send(.delegate(.closed)))

        case .chromeReset:
            resetChrome(&state)
            return .none

        case let .itemRenamed(originalID, renamed):
            if state.previewItem?.id == originalID {
                state.previewItem = renamed
                state.textETag = nil
            }
            return .none

        case let .fileCreated(id):
            state.newlyCreatedFileID = id
            return .none

        case .outsideListingMarked:
            state.previewTraits.set(.outsideListing, to: true)
            return .none

        default:
            return reduceText(&state, action)
        }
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

    /// Only reached for non streamable items: `rowButtonTapped` already set `state.previewItem`
    /// and skipped this for video/audio, which play live instead of downloading.
    func loadPreview(_ state: inout State, item: FileItem) -> Effect<Action> {
        state.previewFileURL = nil
        state.previewPhase = .loading
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            try await send(.previewFileResponse(apiResult { try await filesClient.previewDocument(serverURL, item) }))
        }
        .cancellable(id: CancelID.preview(directoryPath: state.directoryPath), cancelInFlight: true)
    }

    func loadTextContent(_ state: inout State, item: FileItem) -> Effect<Action> {
        state.textContent = nil
        state.textETag = nil
        state.textSaveError = nil
        state.textSaveConflict = nil
        state.textPhase = .loading
        let serverURL = state.serverURL
        let filesClient = filesClient
        let path = item.id
        return .run { send in
            try await send(.textContentResponse(apiResult { try await filesClient.fetchTextContent(serverURL, path) }))
        }
        .cancellable(id: CancelID.preview(directoryPath: state.directoryPath), cancelInFlight: true)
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
                let contents = try await filesClient.fetchTextContent(serverURL, path).content
                guard let url = GoogleDocsPointer.targetURL(fromContents: contents) else {
                    throw FilesClientError.decoding("Google Drive stub has no link")
                }
                return url
            }))
        }
        .cancellable(id: CancelID.googleDocsPointer(directoryPath: state.directoryPath), cancelInFlight: true)
    }
}
