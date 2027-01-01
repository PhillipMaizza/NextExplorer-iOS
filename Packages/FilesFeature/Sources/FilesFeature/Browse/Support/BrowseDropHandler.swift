import ComposableArchitecture
import CoreModels
import FilesSettings
import Foundation

/// What a drop on a folder row, a grid cell or the folder background comes to: the reducer actions
/// to send, and the staged file copies no action takes over, which are deleted at once.
enum BrowseDropHandler {
    struct Resolution: Equatable {
        var actions: [BrowseFeature.Action]
        let discardedFiles: [URL]
    }

    struct Target {
        let folder: FileItem?
        let directoryPath: String
        let canMove: Bool
        let canUpload: Bool
    }

    static func resolve(
        drops: [BrowseDrop],
        listed: [FileItem.ID],
        receiver: DragOrigin,
        target: Target
    ) -> Resolution {
        let plan = BrowseDropPlan(
            drops: drops,
            listed: listed,
            destination: target.folder?.id ?? target.directoryPath,
            receiver: receiver
        )
        let actions = BrowseDropRouter.actions(
            for: plan,
            folder: target.folder,
            directoryPath: target.directoryPath,
            canMove: target.canMove,
            canUpload: target.canUpload
        )
        let taken = Set(BrowseDropRouter.fileURLs(in: actions))
        return Resolution(actions: actions, discardedFiles: plan.fileURLs.filter { !taken.contains($0) })
    }

    /// Deletes the staged copies of a drop that was refused, so none outlives it.
    static func discard(
        _ urls: [URL],
        temporaryDirectory: URL = FileManager.default.temporaryDirectory
    ) {
        for url in urls {
            DroppedFileStaging.discardCopy(at: url, temporaryDirectory: temporaryDirectory)
        }
    }

    /// The same deletion for a reducer that refuses a drop, off the main actor.
    static func discardStagedFiles<Action>(_ urls: [URL]) -> Effect<Action> {
        .run { _ in discard(urls) }
    }
}
