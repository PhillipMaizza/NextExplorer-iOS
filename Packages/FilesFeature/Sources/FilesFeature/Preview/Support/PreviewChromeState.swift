import ComposableArchitecture
import CoreModels

public struct TextPreviewState: Equatable, Sendable {
    enum CloseFlow: Equatable, Sendable {
        case idle
        case confirming
        case savingThenClosing
    }

    enum Notice: Equatable, Sendable {
        case hidden
        case saved
    }

    var closeFlow = CloseFlow.idle
    var notice = Notice.hidden
}

public enum TextPreviewAction: Equatable, Sendable {
    case closeRequested
    case saveAndClose(String)
    case discardAndClose
    case closeCancelled
    case noticeDismissed
}

public struct GalleryChrome: Equatable, Sendable {
    enum Controls: Equatable, Sendable {
        case shown
        case hidden

        var isHidden: Bool {
            self == .hidden
        }

        var toggled: Controls {
            isHidden ? .shown : .hidden
        }
    }

    var controls = Controls.shown
    var playingItemID: FileItem.ID?
    var openedItem: FileItem?
}

public enum GalleryAction: Equatable, Sendable {
    case appeared(FileItem)
    case controlsToggled
    case controlsRevealed
    case playTapped(FileItem.ID)
    case playbackStopped
    case itemOpened(FileItem?)
}

extension BrowseFeature {
    func reducePreviewChrome(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .textPreview(chrome):
            return reduceTextPreview(&state, chrome)

        case let .gallery(chrome):
            reduceGallery(&state, chrome)
            return .none

        case let .textSaveResponse(path, result):
            guard path == state.previewItem?.id else { return .none }
            let isClosing = state.textPreview.closeFlow == .savingThenClosing
            state.textPreview.closeFlow = .idle
            guard case .success = result else { return .none }
            state.textPreview.notice = .saved
            return isClosing ? closeTextEditor(state) : .none

        case .previewEditTapped, .previewEditorClosed, .previewDismissed:
            state.textPreview = TextPreviewState()
            state.gallery = GalleryChrome()
            return .none

        default:
            return .none
        }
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
        .send(state.isPreviewEditing ? .previewEditorClosed : .previewDismissed)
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
