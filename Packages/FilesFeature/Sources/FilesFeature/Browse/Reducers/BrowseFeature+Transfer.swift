import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Localization

extension BrowseFeature {
    func paste(_ state: inout State, into destination: String, keepItemsAfterCopy: Bool) -> Effect<Action> {
        guard let clipboard = state.clipboard, state.canPaste(into: destination) else { return .none }
        let shouldClearClipboard = clipboard.operation == .move || !keepItemsAfterCopy
        return runTransfer(state, TransferRetry(
            items: clipboard.items,
            destination: destination,
            operation: clipboard.operation,
            shouldClearClipboard: shouldClearClipboard
        ))
    }

    func runTransfer(_ state: State, _ retry: TransferRetry) -> Effect<Action> {
        retry.items.isEmpty || state.isPerformingFileAction
            ? .none
            : .send(.transfer(.run(retry, onScreen: Array(state.items), screenWork: state.inFlight)))
    }

    /// A copy or move into the folder on screen: note what it created, and drop the folder's
    /// saved listing so the refresh that follows is a full fetch rather than a revalidation.
    func awaitArrivals(_ state: inout State, from result: TransferResult) {
        let destination = result.destination.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        directoryCacheStore.bound(to: state.cacheScope).remove(state.serverURL, destination)
        guard destination == state.directoryPath else { return }
        state.awaitedArrivalIDs = Set(result.items.filter { !$0.isSkipped }.map {
            $0.to.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        })
        state.arrivalChecksLeft = Constants.arrivalRechecks
    }

    /// After a listing lands: stop waiting once every awaited item is there (or the rechecks run
    /// out), otherwise refetch again shortly.
    func recheckArrivals(_ state: inout State) -> Effect<Action> {
        guard !state.awaitedArrivalIDs.isEmpty else { return .none }
        state.awaitedArrivalIDs.subtract(state.items.ids)
        guard !state.awaitedArrivalIDs.isEmpty, state.arrivalChecksLeft > 0 else {
            state.awaitedArrivalIDs = []
            state.arrivalChecksLeft = 0
            return .none
        }
        state.arrivalChecksLeft -= 1
        let clock = clock
        return .run { send in
            try await clock.sleep(for: Constants.arrivalRecheckDelay)
            await send(.refreshButtonTapped)
        }
        .cancellable(id: state.cancelID(.arrivalRecheck), cancelInFlight: true)
    }

    /// Destination items that share a name with something inbound: minus any that *are* the
    /// inbound item (copying a file into its own folder isn't a real collision; the server
    /// just makes a numbered duplicate).
    static func collidingItems(for retry: TransferRetry, in destinationItems: [FileItem]) -> [FileItem] {
        let incomingNames = Set(retry.items.map(\.name))
        let sourceIDs = Set(retry.items.map(\.id))
        return destinationItems.filter { incomingNames.contains($0.name) && !sourceIDs.contains($0.id) }
    }

    static func transferSuccessMessage(for outcome: TransferOutcome) -> String {
        let moved = outcome.result.movedCount
        let skipped = outcome.result.skippedCount
        let folder = PersonalSpace.folderTitle(outcome.result.destination)
        switch outcome.operation {
        case .move:
            return skipped > 0
                ? L10n.Browse.transferMovedWithSkipped(moved, skipped)
                : L10n.Browse.transferMovedTo(moved, folder)
        case .copy:
            return skipped > 0
                ? L10n.Browse.transferCopiedWithSkipped(moved, skipped)
                : L10n.Browse.transferCopiedTo(moved, folder)
        }
    }
}

extension BrowseFeature.State {
    func canPaste(into destination: String) -> Bool {
        guard let clipboard else { return false }
        return clipboard.canPaste(into: destination, canReceive: access?.canReceive(clipboard.items) ?? false)
    }

    var isClipboardMenuShown: Bool {
        clipboard != nil && !directoryPath.isEmpty
    }

    var canPasteHere: Bool {
        canPaste(into: directoryPath)
    }

    var stagedClipboard: StagedClipboard? {
        guard let clipboard, let first = clipboard.items.first, !isSelecting else { return nil }
        return StagedClipboard(
            title: clipboard.items.count == 1 ? first.name : L10n.Shared.itemCount(clipboard.items.count),
            operation: clipboard.operation,
            refusal: clipboard.refusal(
                into: directoryPath,
                canReceive: access?.canReceive(clipboard.items) ?? false
            )
        )
    }

    var pasteActionTitle: String {
        let count = clipboard?.items.count ?? 0
        return count <= 1 ? L10n.Browse.actionPaste : L10n.Browse.actionPasteCount(count)
    }
}
