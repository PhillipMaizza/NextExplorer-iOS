import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSettings
import FilesSupport
import FilesSupportTestSupport
@testable import FilesTransfers
import FolderPickerFeature
import Foundation
import Localization
import Testing
import TestUtils

/// Moving through the destination picker and the upload review sheet. A move answer writes the shared
/// undo stack, so the fake holds its answer until the test has asserted the send that started it.
@Suite(.isolatedDependencies)
@MainActor
struct BrowseMoveAndUploadReviewTests {
    let incoming = BrowseFixtures.file(TestFile.aText, in: TestFolder.inbox)
    let here = BrowseFixtures.file(TestFile.aText, in: SampleName.documents)

    func makeState() -> BrowseFeature.State {
        BrowseFixtures.state(SampleName.documents, title: TestFolder.docs, access: BrowseFixtures.writableAccess)
    }

    func picked(_ name: String, id: UUID) -> PickedFile {
        PickedFile(id: id, fileURL: URL(fileURLWithPath: "/tmp/\(name)"), fileName: name, size: 10)
    }

    func installGatedTransfer(_ deps: inout DependencyValues, events: LockIsolated<[String]>, gate: AsyncGate) {
        deps.filesClient.browse = { _, path in
            BrowseResult(items: [], access: BrowseTestSupport.readOnlyAccess, path: path)
        }
        deps.filesClient.transferItems = { _, items, destination, operation, _ in
            events.withValue { $0.append("\(operation) \(items.map(\.id)) to \(destination)") }
            try await gate.wait()
            return BrowseFixtures.transferResult(items, to: destination)
        }
    }

    // MARK: Destination picker

    @Test("Move presents the destination picker for the item")
    func moveTappedPresentsTheDestinationPicker() async {
        let store = BrowseFixtures.store(makeState())

        await store.send(.moveButtonTapped(here))
        await store.receive(\.transfer.pickDestination) {
            $0.transfer.destinationPicker = DestinationPickerFeature.State(
                serverURL: BrowseTestSupport.serverURL,
                items: [here]
            )
        }
    }

    func receiveCopyToArchive(_ store: TestStoreOf<BrowseFeature>, gate: AsyncGate) async {
        await store.receive(\.transfer.transferConflictCheckResponse) {
            $0.transfer.phase = $0.transfer.phase.keepingBoth
        }
        gate.open()
        await store.receive(\.transfer.transferResponse.success) {
            $0.isPerformingFileAction = false
            $0.transfer.phase = .idle
            $0.$undoStack.withLock {
                $0.record(FileUndoEntry(.created([BrowseFixtures.file(TestFile.aText, in: TestFolder.archive)])))
            }
        }
        await store.receive(\.transfer.delegate.transferred) {
            $0.transfer.transferSuccessMessage = L10n.Browse.transferCopiedTo(1, TestFolder.archive)
            $0.toast.raise(.transferred(L10n.Browse.transferCopiedTo(1, TestFolder.archive), canUndo: true))
        }
        await store.receive(.delegate(.directoryContentsChanged))
        await store.receive(.delegate(.contentsChanged(.everything)))
    }

    @Test("Copy To presents the picker in copy mode, and confirming copies instead of moving")
    func copyToRunsACopyTransfer() async {
        let gate = AsyncGate()
        let events = LockIsolated<[String]>([])
        let store = BrowseFixtures.store(makeState()) {
            installGatedTransfer(&$0, events: events, gate: gate)
        }

        await store.send(.copyToButtonTapped(here))
        await store.receive(\.transfer.pickDestination) {
            $0.transfer.destinationPicker = DestinationPickerFeature.State(
                serverURL: BrowseTestSupport.serverURL,
                items: [here],
                isCopy: true
            )
        }
        #expect(store.state.transfer.destinationPicker?.purpose == .copy)
        await store
            .send(.transfer(.destinationPicker(.presented(.delegate(.confirmed(destination: TestFolder.archive)))))) {
                $0.transfer.destinationPicker = nil
            }
        await store.receive(\.transfer.delegate.destinationChosen)
        await store.receive(\.transfer.run) {
            $0.isPerformingFileAction = true
            $0.transfer.phase = .running(BrowseFeature.TransferRetry(
                items: [here], destination: TestFolder.archive, operation: .copy, shouldClearClipboard: false
            ), progress: 0)
        }
        await receiveCopyToArchive(store, gate: gate)
        #expect(events.value == ["copy [\"\(here.id)\"] to Archive"])
    }

    @Test("Bulk move presents the picker with the selection in listing order and leaves select mode")
    func bulkMovePresentsThePickerWithTheSelectionAndExitsSelectMode() async {
        let first = BrowseFixtures.file(TestFile.aText, in: SampleName.documents)
        let second = BrowseFixtures.file(TestFile.bText, in: SampleName.documents)
        var state = makeState()
        state.items = [first, second]
        state.isSelecting = true
        state.selectedItemIDs = [first.id, second.id]
        let store = BrowseFixtures.store(state)

        await store.send(.bulkMoveButtonTapped) {
            $0.isSelecting = false
            $0.selectedItemIDs = []
        }
        await store.receive(\.transfer.pickDestination) {
            $0.transfer.destinationPicker = DestinationPickerFeature.State(
                serverURL: BrowseTestSupport.serverURL,
                items: [first, second]
            )
        }
    }

    @Test("Cancelling the picker dismisses it and transfers nothing")
    func destinationPickerCancelDismissesWithoutTransferring() async {
        var state = makeState()
        state.transfer.destinationPicker = DestinationPickerFeature.State(
            serverURL: BrowseTestSupport.serverURL,
            items: [incoming]
        )
        // No transferItems override: a request fails the test as unimplemented.
        let store = BrowseFixtures.store(state)

        await store.send(.transfer(.destinationPicker(.presented(.delegate(.cancelled))))) {
            $0.transfer.destinationPicker = nil
        }
    }

    /// A move to another folder checks that folder for name clashes first, then transfers, and records
    /// where each item came from so undo can move it back.
    func receiveMoveToArchive(
        _ store: TestStoreOf<BrowseFeature>,
        moved: [String],
        message: String,
        gate: AsyncGate
    ) async {
        await store.receive(\.transfer.transferConflictCheckResponse) {
            $0.transfer.phase = $0.transfer.phase.keepingBoth
        }
        gate.open()
        await store.receive(\.transfer.transferResponse.success) {
            $0.isPerformingFileAction = false
            $0.transfer.phase = .idle
            $0.$undoStack.withLock {
                $0.record(FileUndoEntry(.moved(moved.map {
                    FileUndoEntry.MovedItem(
                        item: BrowseFixtures.file($0, in: TestFolder.archive),
                        originalParent: TestFolder.inbox
                    )
                })))
            }
        }
        await store.receive(\.transfer.delegate.transferred) {
            $0.transfer.transferSuccessMessage = message
            $0.toast.raise(.transferred(message, canUndo: true))
        }
        await store.receive(.delegate(.directoryContentsChanged))
        await store.receive(.delegate(.contentsChanged(.everything)))
    }

    @Test("Confirming the picker moves the items to the chosen folder and leaves the copy clipboard alone")
    func destinationPickerConfirmRunsAMoveTransfer() async {
        var state = makeState()
        state.$clipboard.withLock { $0 = FileClipboard(
            items: [BrowseFixtures.file("copied.txt", in: TestFolder.inbox)],
            operation: .copy
        ) }
        state.transfer.destinationPicker = DestinationPickerFeature.State(
            serverURL: BrowseTestSupport.serverURL,
            items: [incoming]
        )
        let gate = AsyncGate()
        let events = LockIsolated<[String]>([])
        let store = BrowseFixtures.store(state) {
            $0.filesClient.browse = { _, path in
                events.withValue { $0.append("list \(path)") }
                return BrowseResult(items: [], access: BrowseTestSupport.readOnlyAccess, path: path)
            }
            $0.filesClient.transferItems = { _, items, destination, operation, _ in
                events.withValue { $0.append("\(operation) \(items.map(\.id)) to \(destination)") }
                try await gate.wait()
                return BrowseFixtures.transferResult(items, to: destination)
            }
        }

        await store
            .send(.transfer(.destinationPicker(.presented(.delegate(.confirmed(destination: TestFolder.archive)))))) {
                $0.transfer.destinationPicker = nil
            }
        await store.receive(\.transfer.delegate.destinationChosen)
        await store.receive(\.transfer.run) {
            $0.isPerformingFileAction = true
            $0.transfer.phase = .running(BrowseFeature.TransferRetry(
                items: [incoming], destination: TestFolder.archive, operation: .move, shouldClearClipboard: false
            ), progress: 0)
        }
        await receiveMoveToArchive(
            store,
            moved: [TestFile.aText],
            message: L10n.Browse.transferMovedTo(1, TestFolder.archive),
            gate: gate
        )
        #expect(events.value == ["list Archive", "move [\"Inbox/a.txt\"] to Archive"])
    }

    @Test("A second move with the same message raises its toast again")
    func aRepeatedMoveMessageIsRaisedAgain() async {
        var state = makeState()
        state.transfer.transferSuccessMessage = L10n.Browse.transferMovedTo(1, TestFolder.archive)
        state.transfer.destinationPicker = DestinationPickerFeature.State(
            serverURL: BrowseTestSupport.serverURL,
            items: [incoming]
        )
        let gate = AsyncGate()
        let store = BrowseFixtures.store(state) {
            $0.filesClient.browse = { _, path in
                BrowseResult(items: [], access: BrowseTestSupport.readOnlyAccess, path: path)
            }
            $0.filesClient.transferItems = { _, items, destination, _, _ in
                try await gate.wait()
                return BrowseFixtures.transferResult(items, to: destination)
            }
        }

        await store
            .send(.transfer(.destinationPicker(.presented(.delegate(.confirmed(destination: TestFolder.archive)))))) {
                $0.transfer.destinationPicker = nil
            }
        await store.receive(\.transfer.delegate.destinationChosen)
        await store.receive(\.transfer.run) {
            $0.isPerformingFileAction = true
            $0.transfer.transferSuccessMessage = nil
            $0.transfer.phase = .running(BrowseFeature.TransferRetry(
                items: [incoming], destination: TestFolder.archive, operation: .move, shouldClearClipboard: false
            ), progress: 0)
        }
        await receiveMoveToArchive(
            store,
            moved: [TestFile.aText],
            message: L10n.Browse.transferMovedTo(1, TestFolder.archive),
            gate: gate
        )
    }

    @Test("The move message reports how many items the server skipped")
    func moveViaPickerSuccessMessageReportsSkippedItems() async {
        let second = BrowseFixtures.file(TestFile.bText, in: TestFolder.inbox)
        let third = BrowseFixtures.file(TestFile.cText, in: TestFolder.inbox)
        var state = makeState()
        state.transfer.destinationPicker = DestinationPickerFeature.State(
            serverURL: BrowseTestSupport.serverURL,
            items: [incoming, second, third]
        )
        let gate = AsyncGate()
        let store = BrowseFixtures.store(state) {
            $0.filesClient.browse = { _, path in BrowseResult(
                items: [],
                access: BrowseTestSupport.readOnlyAccess,
                path: path
            ) }
            $0.filesClient.transferItems = { _, items, destination, _, _ in
                try await gate.wait()
                return BrowseFixtures.transferResult([items[0], items[1]], to: destination, skipping: [items[2]])
            }
        }

        await store
            .send(.transfer(.destinationPicker(.presented(.delegate(.confirmed(destination: TestFolder.archive)))))) {
                $0.transfer.destinationPicker = nil
            }
        await store.receive(\.transfer.delegate.destinationChosen)
        await store.receive(\.transfer.run) {
            $0.isPerformingFileAction = true
            $0.transfer.phase = .running(BrowseFeature.TransferRetry(
                items: [incoming, second, third], destination: TestFolder.archive, operation: .move,
                shouldClearClipboard: false
            ), progress: 0)
        }
        await receiveMoveToArchive(
            store,
            moved: [TestFile.aText, TestFile.bText],
            message: L10n.Browse.transferMovedWithSkipped(2, 1),
            gate: gate
        )
    }

    // MARK: Upload review

    @Test("Confirming the review sheet hands the files to the upload queue with the chosen destination")
    func confirmingTheReviewSheetEnqueuesWithTheChosenDestination() async {
        var state = makeState()
        let files = [picked(TestFile.aPhoto, id: UUID(0)), picked(TestFile.bText, id: UUID(1))]
        state.uploads.uploadReview = UploadReviewFeature.State(
            serverURL: BrowseTestSupport.serverURL,
            files: files,
            startingDestination: SampleName.documents
        )
        let store = BrowseFixtures.store(state)

        await store.send(.uploads(.uploadReview(.presented(.delegate(.confirmed(
            files: files,
            destination: "Documents/Trips"
        )))))) {
            $0.uploads.uploadReview = nil
        }
        await store.receive(\.uploads.delegate.uploadRequested)
        await store.receive(.delegate(.tab(.uploadRequested([
            PendingUpload(
                id: UUID(0),
                fileURL: URL(fileURLWithPath: TestPath.tmpAPhoto),
                fileName: TestFile.aPhoto,
                destination: "Documents/Trips",
                size: files[0].size
            ),
            PendingUpload(
                id: UUID(1),
                fileURL: URL(fileURLWithPath: TestPath.tmpBText),
                fileName: TestFile.bText,
                destination: "Documents/Trips",
                size: files[1].size
            ),
        ]))))
    }
}
