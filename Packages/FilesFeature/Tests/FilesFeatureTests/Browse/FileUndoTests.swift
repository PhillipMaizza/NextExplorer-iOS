import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct FileUndoTests {
    private let serverURL = URL(fileURLWithPath: "/")
    private let answers = AsyncGate(isOpen: true)
    private let access = FileAccess(
        canRead: true,
        canWrite: true,
        canUpload: true,
        canDelete: true,
        canShare: true,
        canDownload: true
    )
    private let now = MockDate.date.addingTimeInterval(100)

    private enum AccessRuleSource {
        static let access = "access"
    }

    private func folder(
        _ name: String,
        in path: String,
        modified: Date = MockDate.date,
        readOnly: String? = nil
    ) -> FileItem {
        FileItem(
            name: name,
            path: path,
            dateModified: modified,
            size: 0,
            kind: FileItem.directoryKind,
            readOnly: readOnly
        )
    }

    private func file(_ name: String, in path: String, size: Int64, kind: String) -> FileItem {
        FileItem(name: name, path: path, dateModified: now, size: size, kind: kind)
    }

    private func installDuplicateFakes(
        _ deps: inout DependencyValues,
        gate: AsyncGate,
        deleted: LockIsolated<[FileItem]>
    ) {
        deps.filesClient.transferItems = { _, _, destination, _, _ in
            try await gate.wait()
            return TransferResult(destination: destination, items: [.init(from: "Docs/Misc", to: "Docs/Misc (2)")])
        }
        deps.filesClient.deleteItems = { _, items, _, _ in
            deleted.setValue(items)
            return DeleteOutcome()
        }
    }

    private func installMoveFakes(
        _ deps: inout DependencyValues,
        gate: AsyncGate,
        moves: LockIsolated<[[String]]>,
        destinations: LockIsolated<[String]>
    ) {
        let access = access
        deps.filesClient.browse = { _, path in BrowseResult(items: [], access: access, path: path) }
        deps.filesClient.transferItems = { _, items, destination, _, _ in
            try await gate.wait()
            moves.withValue { $0.append(items.map(\.id)) }
            destinations.withValue { $0.append(destination) }
            return TransferResult(destination: destination, items: items.map {
                .init(from: $0.id, to: "\(destination)/\($0.name)")
            })
        }
    }

    private func state(_ path: String, items: [FileItem]) -> BrowseFeature.State {
        var state = BrowseFeature.State(serverURL: serverURL, directoryPath: path, title: path)
        state.items = IdentifiedArray(uniqueElements: items)
        state.access = access
        state.phase = .loaded
        return state
    }

    private func store(
        _ state: BrowseFeature.State,
        configure: (inout DependencyValues) -> Void
    ) -> TestStoreOf<BrowseFeature> {
        TestStore(initialState: state) {
            BrowseFeature()
        } withDependencies: {
            $0.date = .constant(now)
            configure(&$0)
            $0.holdFileActions(answers)
        }
    }

    /// The transfer and rename responses write the shared undo stack, so the fakes hold their answer
    /// until the test has asserted the send that started them.
    @Test(arguments: [nil, AccessRuleSource.access])
    func aDuplicateShowsInTheListingAtOnceAndUndoDeletesIt(sourceRule: String?) async {
        let misc = folder("Misc", in: TestFolder.docs, readOnly: sourceRule)
        var initial = state(TestFolder.docs, items: [misc])
        initial.selectedItemIDs = [misc.id]
        let copy = folder("Misc (2)", in: TestFolder.docs, modified: now)
        let deleted = LockIsolated<[FileItem]>([])
        let gate = AsyncGate()

        let store = store(initial) { installDuplicateFakes(&$0, gate: gate, deleted: deleted) }

        await store.send(.duplicateSelectionButtonTapped)
        await store.receive(\.transfer.perform) {
            $0.isPerformingFileAction = true
            $0.transfer.phase = .running(BrowseFeature.TransferRetry(
                items: [misc], destination: TestFolder.docs, operation: .copy, shouldClearClipboard: false,
                resolution: .keepBoth, itemsToReplace: []
            ), progress: 0)
        }
        gate.open()
        await store.receive(\.transfer.transferResponse.success) {
            $0.isPerformingFileAction = false
            $0.transfer.phase = .idle
            $0.$undoStack.withLock { $0 = [FileUndoEntry(.created([copy]))] }
        }
        await store.receive(\.transfer.delegate.transferred) {
            BrowseFixtures.noteOnScreenTransfer(&$0, L10n.Browse.transferCopiedTo(1, TestFolder.docs))
            $0.items = IdentifiedArray(uniqueElements: [misc, copy])
            $0.selectedItemIDs = [copy.id]
            $0.scrollTargetID = copy.id
            $0.awaitedArrivalIDs = ["Docs/Misc (2)"]
            $0.arrivalChecksLeft = 3
        }
        await store.receive(.delegate(.directoryContentsChanged))
        await store.receive(.delegate(.contentsChanged(.everything)))

        await store.undo(holding: answers)
        await store.receive(\.undoResponse.success) { $0.isPerformingFileAction = false }
        await store.receive(.delegate(.directoryContentsChanged))
        await store.receive(.delegate(.contentsChanged(.everything)))
        await store.finish()

        #expect(deleted.value.map(\.id) == ["Docs/Misc (2)"])
    }

    private func dropReport(
        _ report: FileItem,
        on archive: FileItem,
        store: TestStoreOf<BrowseFeature>,
        gate: AsyncGate,
        recording movedEntry: FileUndoEntry
    ) async {
        let retry = BrowseFeature.TransferRetry(
            items: [report], destination: TestPath.docsArchive, operation: .move, shouldClearClipboard: false
        )

        await store.send(.itemsDroppedOnFolder(ids: [report.id], folder: archive))
        await store.receive(\.transfer.run) {
            $0.isPerformingFileAction = true
            $0.transfer.phase = .running(retry, progress: 0)
        }
        await store.receive(\.transfer.transferConflictCheckResponse.success) {
            $0.transfer.phase = .running(retry.resolved(.keepBoth), progress: 0)
        }
        gate.open()
        await store.receive(\.transfer.transferResponse.success) {
            $0.isPerformingFileAction = false
            $0.transfer.phase = .idle
            $0.$undoStack.withLock { $0 = [movedEntry] }
        }
        await store.receive(\.transfer.delegate.transferred) {
            $0.transfer.transferSuccessMessage = L10n.Browse.transferMovedTo(1, TestFolder.archive)
            $0.toast.raise(.transferred(L10n.Browse.transferMovedTo(1, TestFolder.archive), canUndo: true))
            $0.items = IdentifiedArray(uniqueElements: [archive])
        }
        await store.receive(.delegate(.directoryContentsChanged))
        await store.receive(.delegate(.contentsChanged(.everything)))
    }

    @Test
    func undoingAMoveMovesTheItemsBackToWhereTheyCameFrom() async {
        let report = file(SampleName.reportPDF, in: TestFolder.docs, size: 10, kind: TestKind.pdf)
        let archive = folder(TestFolder.archive, in: TestFolder.docs)
        let movedReport = file(SampleName.reportPDF, in: TestPath.docsArchive, size: 10, kind: TestKind.pdf)
        let movedEntry = FileUndoEntry(.moved([FileUndoEntry.MovedItem(
            item: movedReport,
            originalParent: TestFolder.docs
        )]))
        let moves = LockIsolated<[[String]]>([])
        let destinations = LockIsolated<[String]>([])
        let gate = AsyncGate()

        let store = store(state(TestFolder.docs, items: [report, archive])) {
            installMoveFakes(&$0, gate: gate, moves: moves, destinations: destinations)
        }
        await dropReport(report, on: archive, store: store, gate: gate, recording: movedEntry)

        await store.undo(holding: answers)
        await store.receive(\.undoResponse.success) {
            $0.isPerformingFileAction = false
            $0.$redoStack.withLock { $0 = [movedEntry] }
        }
        await store.receive(.delegate(.directoryContentsChanged))
        await store.receive(.delegate(.contentsChanged(.everything)))
        await store.finish()

        #expect(moves.value == [[TestPath.docsReportPDF], ["Docs/Archive/report.pdf"]])
        #expect(destinations.value == [TestPath.docsArchive, TestFolder.docs])
    }

    @Test
    func undoingARenameRestoresTheOldName() async {
        let original = file(SampleName.vacationJPG, in: SampleName.photos, size: 0, kind: TestKind.photo)
        let renamedItem = file(SampleName.beachJPG, in: SampleName.photos, size: 0, kind: TestKind.photo)
        var initial = state(SampleName.photos, items: [original])
        initial.renameSheetItem = original
        let renames = LockIsolated<[String]>([])
        let gate = AsyncGate()

        let store = store(initial) {
            $0.filesClient.renameItem = { _, item, newName in
                try await gate.wait()
                renames.withValue { $0.append("\(item.id)>\(newName)") }
                return item.id == renamedItem.id ? original : renamedItem
            }
        }

        await store.send(.renameConfirmed(SampleName.beachJPG)) { $0.isPerformingFileAction = true }
        gate.open()
        await store.receive(\.renameResponse.success) {
            $0.isPerformingFileAction = false
            $0.renameSheetItem = nil
            $0.items = IdentifiedArray(uniqueElements: [renamedItem])
            $0.$undoStack.withLock { $0 = [FileUndoEntry(.renamed(renamedItem, previousName: SampleName.vacationJPG))] }
        }
        await store.receive(\.delegate.contentsChanged)
        await store.receive(.delegate(.renamed))

        await store.undo(holding: answers)
        await store.receive(\.undoResponse.success) {
            $0.isPerformingFileAction = false
            $0.$redoStack.withLock { $0 = [FileUndoEntry(.renamed(renamedItem, previousName: SampleName.vacationJPG))] }
            $0.reveal = .select(original.id)
        }
        await store.receive(.delegate(.directoryContentsChanged))
        await store.receive(.delegate(.contentsChanged(.everything)))
        await store.finish()

        #expect(renames.value == ["Photos/vacation.jpg>beach.jpg", "Photos/beach.jpg>vacation.jpg"])
    }

    private func moved(_ name: String, from parent: String) -> FileUndoEntry.MovedItem {
        FileUndoEntry.MovedItem(
            item: file(name, in: TestPath.docsArchive, size: 1, kind: TestKind.text), originalParent: parent
        )
    }

    @Test("An undo that loses the connection halfway keeps the part it did not do")
    func anInterruptedUndoKeepsTheRest() async {
        let done = moved(TestFile.aText, from: TestFolder.docs)
        let left = moved(TestFile.bText, from: TestFolder.trip)
        let initial = state(TestFolder.docs, items: [])
        initial.$undoStack.withLock { $0 = [FileUndoEntry(.moved([done, left]))] }
        let message = FilesClientError.offline.message(titled: L10n.Error.undoFailed)
        let store = store(initial) {
            $0.filesClient.transferItems = { _, items, destination, _, _ in
                guard destination == TestFolder.docs else { throw FilesClientError.offline }
                return TransferResult(destination: destination, items: items.map {
                    .init(from: $0.id, to: "\(destination)/\($0.name)")
                })
            }
        }

        await store.undo(holding: answers)
        await store.receive(\.undoLeftToRepeat) {
            $0.$undoStack.withLock { $0 = [FileUndoEntry(.moved([left]))] }
        }
        await store.receive(\.undoResponse.failure) {
            $0.isPerformingFileAction = false
            $0.fileActionErrorMessage = message
            $0.toast.raise(.warning(message))
        }
        await store.receive(.delegate(.directoryContentsChanged))
    }

    @Test("Redo follows the name the server gave an item whose old name was taken")
    func redoFollowsTheNameTheUndoLandedOn() async {
        let entry = moved(TestFile.aText, from: TestFolder.docs)
        let initial = state(TestFolder.trip, items: [])
        initial.$undoStack.withLock { $0 = [FileUndoEntry(.moved([entry]))] }
        let store = store(initial) {
            $0.filesClient.transferItems = { _, items, destination, _, _ in
                TransferResult(destination: destination, items: [
                    .init(from: items[0].id, to: "\(destination)/\(TestFile.bText)"),
                ])
            }
        }

        await store.undo(holding: answers)
        await store.receive(\.undoResponse.success) {
            $0.isPerformingFileAction = false
            $0.$redoStack.withLock { $0 = [FileUndoEntry(.moved([moved(TestFile.bText, from: TestFolder.docs)]))] }
        }
        await store.receive(.delegate(.directoryContentsChanged))
        await store.receive(.delegate(.contentsChanged(.everything)))
    }

    @Test
    func nothingToUndoDoesNothing() async {
        let store = store(state(TestFolder.docs, items: [])) { _ in }
        await store.send(.undoButtonTapped)
    }
}
