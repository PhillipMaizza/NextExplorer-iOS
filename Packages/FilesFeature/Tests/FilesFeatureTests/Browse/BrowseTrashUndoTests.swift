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
struct BrowseTrashUndoTests {
    private enum Constants {
        static let firstTrashID = "t1"
        static let secondTrashID = "t2"
        static let restoredName = "vacation 2.jpg"
    }

    private let photo = BrowseFixtures.file(SampleName.vacationJPG, in: TestFolder.docs)
    private let notes = BrowseFixtures.file(TestFile.aText, in: TestFolder.docs)
    private let answers = AsyncGate(isOpen: true)

    func installTrashFakes(
        _ deps: inout DependencyValues,
        deletes: LockIsolated<[Bool]>,
        restored: LockIsolated<[TrashTarget]>,
        trashID: LockIsolated<String>
    ) {
        deps.filesClient.deleteItems = { _, items, permanent, _ in
            deletes.withValue { $0.append(permanent) }
            return DeleteOutcome(items: items.map {
                .init(path: $0.id, status: .trashed, trashItemID: trashID.value)
            })
        }
        deps.filesClient.restoreTrash = { _, target, _, _, _ in
            restored.withValue { $0.append(target) }
            return TrashActionResult(items: [.init(key: Constants.firstTrashID, status: .restored)])
        }
    }

    func confirmDelete(_ store: TestStoreOf<BrowseFeature>, trashed: FileUndoEntry) async {
        await store.send(.delete(.deleteConfirmed(permanent: false))) {
            $0.delete.deletingIDs = [photo.id]
            $0.isPerformingFileAction = true
            $0.delete.phase = .idle
            $0.delete.inFlight.insert(.fileAction)
        }
        await store.receive(\.delete.deleteResponse) {
            $0.delete.deletingIDs = []
            $0.isPerformingFileAction = false
            $0.delete.inFlight.remove(.fileAction)
            $0.$undoStack.withLock { $0 = [trashed] }
        }
        await store.receive(\.delete.delegate.deleted) {
            $0.items = [notes]
            $0.trashNotice = .init(count: 1, sequence: 1)
            $0.toast.raise(.movedToTrash(count: 1, canUndo: true))
        }
        await store.receive(\.delegate.contentsChanged)
        await store.receive(.delegate(.removed))
    }

    @Test("Undo after Move to Trash restores the item and selects it; Redo puts it back in the trash")
    func undoRestoresAndRedoTrashesAgain() async {
        var state = BrowseFixtures.loadedState(TestFolder.docs, items: [photo, notes])
        state.delete.phase = .confirming(.item(photo), .idle)
        let restored = LockIsolated<[TrashTarget]>([])
        let deletes = LockIsolated<[Bool]>([])
        let trashID = LockIsolated(Constants.firstTrashID)
        let store = BrowseFixtures.store(state) {
            $0.directoryCacheStore = .inMemory()
            installTrashFakes(&$0, deletes: deletes, restored: restored, trashID: trashID)
            $0.holdFileActions(answers)
        }
        let trashed = FileUndoEntry(.trashed([.init(item: photo, trashID: Constants.firstTrashID)]))

        await confirmDelete(store, trashed: trashed)

        await store.undo(holding: answers)
        await store.receive(\.undoResponse.success) {
            $0.isPerformingFileAction = false
            $0.$redoStack.withLock { $0 = [trashed] }
            $0.reveal = .select(photo.id)
        }
        await store.receive(.delegate(.directoryContentsChanged))
        await store.receive(.delegate(.contentsChanged(.everything)))
        #expect(restored.value == [.items([Constants.firstTrashID])])

        trashID.setValue(Constants.secondTrashID)
        await store.redo(holding: answers)
        await store.receive(\.redoResponse.success) {
            $0.isPerformingFileAction = false
            $0.$undoStack.withLock {
                $0 = [FileUndoEntry(.trashed([.init(item: photo, trashID: Constants.secondTrashID)]))]
            }
        }
        await store.receive(.delegate(.directoryContentsChanged))
        await store.receive(.delegate(.contentsChanged(.everything)))
        #expect(deletes.value == [false, false])
    }

    @Test("A restore the server renamed is redone under its new name; one it did not restore is left out")
    func restoredPairsByTrashIDAndTakesTheNewName() throws {
        let entry = try BrowseFeature.restored(
            [.init(item: photo, trashID: Constants.firstTrashID), .init(item: notes, trashID: Constants.secondTrashID)],
            by: TrashActionResult(items: [
                .init(key: Constants.secondTrashID, status: .blocked),
                .init(key: Constants.firstTrashID, status: .restored, restoredName: Constants.restoredName),
            ])
        )

        #expect(entry == FileUndoEntry(.trashed([
            .init(item: photo.changing(name: Constants.restoredName), trashID: Constants.firstTrashID),
        ])))
    }

    @Test("Undo that restores nothing says why and leaves nothing to redo")
    func undoThatRestoresNothingSaysWhy() async {
        let state = BrowseFixtures.loadedState(TestFolder.docs, items: [notes])
        state.$undoStack
            .withLock { $0 = [FileUndoEntry(.trashed([.init(item: photo, trashID: Constants.firstTrashID)]))] }
        let store = BrowseFixtures.store(state) {
            $0.filesClient.restoreTrash = { _, _, _, _, _ in
                TrashActionResult(items: [.init(key: Constants.firstTrashID, status: .blocked)])
            }
            $0.holdFileActions(answers)
        }

        await store.undo(holding: answers)
        await store.receive(\.undoResponse.failure) {
            $0.isPerformingFileAction = false
            $0.fileActionErrorMessage = "\(L10n.Error.undoFailed)\n\(L10n.Trash.failureBlocked)"
            $0.toast.raise(.warning("\(L10n.Error.undoFailed)\n\(L10n.Trash.failureBlocked)"))
        }
        await store.receive(.delegate(.directoryContentsChanged))
        #expect(store.state.redoStack.isEmpty)
    }

    @Test("A permanent delete leaves nothing to undo")
    func permanentDeleteRecordsNoUndo() async {
        var state = BrowseFixtures.loadedState(TestFolder.docs, items: [photo])
        state.delete.phase = .confirming(.item(photo), .idle)
        let store = BrowseFixtures.store(state) {
            $0.directoryCacheStore = .inMemory()
            $0.filesClient.deleteItems = { _, items, _, _ in
                DeleteOutcome(items: items.map { .init(path: $0.id, status: .deleted) })
            }
        }

        await store.send(.delete(.deleteConfirmed(permanent: true))) {
            $0.delete.deletingIDs = [photo.id]
            $0.isPerformingFileAction = true
            $0.delete.phase = .idle
            $0.delete.inFlight.insert(.fileAction)
        }
        await store.receive(\.delete.deleteResponse) {
            $0.delete.deletingIDs = []
            $0.isPerformingFileAction = false
            $0.delete.inFlight.remove(.fileAction)
        }
        await store.receive(\.delete.delegate.deleted) {
            $0.items = []
        }
        await store.receive(\.delegate.contentsChanged)
        await store.receive(.delegate(.removed))
        #expect(store.state.undoStack.isEmpty)
    }
}
