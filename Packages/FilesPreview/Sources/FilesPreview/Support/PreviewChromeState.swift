import ComposableArchitecture
import CoreModels

public struct TextPreviewState: Equatable, Sendable {
    public enum CloseFlow: Equatable, Sendable {
        case idle
        case confirming
        case savingThenClosing
    }

    public enum Notice: Equatable, Sendable {
        case hidden
        case saved
    }

    var closeFlow = CloseFlow.idle
    var notice = Notice.hidden
    var draft: String?
}

public enum TextPreviewAction: Equatable, Sendable {
    case closeRequested
    case saveAndClose(String)
    case discardAndClose
    case closeCancelled
    case closeAlertDismissed
    case draftEdited(String)
    case noticeDismissed
}

public struct GalleryChrome: Equatable, Sendable {
    public enum Controls: Equatable, Sendable {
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
    case playButtonTapped(FileItem.ID)
    case playbackStopped
    case itemOpened(FileItem?)
}
