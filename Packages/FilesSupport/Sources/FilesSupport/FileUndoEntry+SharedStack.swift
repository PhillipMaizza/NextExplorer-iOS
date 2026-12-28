import ComposableArchitecture
import CoreModels

public extension FileUndoEntry {
    static func forgetCreation(of path: String) {
        @Shared(.inMemory(sharedKey)) var undoStack: [FileUndoEntry] = []
        $undoStack.withLock { $0.forgetCreation(of: path) }
    }
}
