import ComposableArchitecture
import FilesSettings
import Foundation

public struct BrowseToastSlot: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case warning(String)
        case success(String)
        case clipboardStaged(String, isInPreview: Bool)
        case failure(String)
        case downloaded(String, isInPreview: Bool)
        case transferred(String, canUndo: Bool)
        case movedToTrash(count: Int, canUndo: Bool)
        case transferFailed(String)
    }

    private(set) var count = 0
    private(set) var kind: Kind?

    var id: String {
        "browse-toast-\(count)"
    }

    mutating func raise(_ kind: Kind) {
        count += 1
        self.kind = kind
    }

    mutating func dismiss() {
        kind = nil
    }
}

public enum BrowsePresentation: Hashable, Sendable {
    case sort
    case peek
    case upload(UploadReviewFeature.Picker)
}

extension BrowseFeature.State {
    mutating func raiseInspectorToast(_ kind: BrowseToastSlot.Kind) {
        #if os(iOS)
            padToast.raise(kind)
        #else
            toast.raise(kind)
        #endif
    }

    var canUndoTrashing: Bool {
        #if os(macOS)
            undoStack.last?.isTrashing == true
        #else
            false
        #endif
    }
}
