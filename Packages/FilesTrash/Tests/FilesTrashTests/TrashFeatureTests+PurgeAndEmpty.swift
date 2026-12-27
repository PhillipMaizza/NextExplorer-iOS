import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesTrash
import Foundation
import Localization
import Testing
import TestUtils

extension TrashFeatureTests {
    @Test("Delete Permanently asks, then purges and counts failures")
    func purge() async {
        let store = store(loadedState([report, notes])) {
            $0.filesClient.purgeTrash = { _, ids, forget in
                #expect(ids == ["t1", "t3"])
                #expect(!forget)
                return TrashActionResult(items: [
                    .init(key: "t1", status: .purged, name: SampleName.reportPDF),
                    .init(key: "t3", status: .busy, name: SampleName.notesText),
                ])
            }
            $0.filesClient.fetchTrash = { _ in Self.listing([notes]) }
        }

        await store.send(.deletePermanentlyButtonTapped([report, notes])) {
            $0.confirmation = .purge([report, notes])
            $0.confirmPhase = .confirming
        }
        await store.send(.confirmationConfirmed) { $0.confirmPhase = .running }
        await store.receive(\.purgeResponse.success) {
            $0.confirmPhase = .idle
            $0.confirmation = nil
            $0.notice = TrashNotice(
                title: L10n.Trash.deletedPermanently(1),
                reason: L10n.Trash.notDeletedNamed(SampleName.notesText) + "\n" + L10n.Trash.failureBusy,
                kind: .partial,
                sequence: 1
            )
        }
        await store.receive(\.loadResponse.success) { $0.items = [notes] }
    }

    @Test("Forget sends the administrator's forget flag")
    func forget() async {
        let store = store(loadedState([gone])) {
            $0.filesClient.purgeTrash = { _, _, forget in
                #expect(forget)
                return TrashActionResult(items: [.init(key: "t4", status: .forgotten, name: TestFile.goneText)])
            }
            $0.filesClient.fetchTrash = { _ in Self.listing([]) }
        }

        await store.send(.forgetButtonTapped(gone)) {
            $0.confirmation = .forget(gone)
            $0.confirmPhase = .confirming
        }
        await store.send(.confirmationConfirmed) { $0.confirmPhase = .running }
        await store.receive(\.purgeResponse.success) {
            $0.confirmPhase = .idle
            $0.confirmation = nil
            $0.notice = TrashNotice(title: L10n.Trash.deletedPermanently(1), reason: nil, kind: .success, sequence: 1)
        }
        await store.receive(\.loadResponse.success) { $0.items = [] }
    }

    @Test("Empty Trash asks, empties, and says what stayed behind")
    func empty() async {
        let store = store(loadedState([report, notes])) {
            $0.filesClient.purgeTrash = { _, ids, forget in
                #expect(!forget)
                return TrashActionResult(items: zip(ids, [.purged, .unavailable]).map { .init(key: $0, status: $1) })
            }
            $0.filesClient.fetchTrash = { _ in Self.listing([]) }
        }

        await store.send(.emptyTrashButtonTapped) {
            $0.confirmation = .empty([report, notes])
            $0.confirmPhase = .confirming
        }
        await store.send(.emptyTrashButtonTapped)
        await store.send(.confirmationConfirmed) { $0.confirmPhase = .running }
        await store.receive(\.emptyResponse.success) {
            $0.confirmPhase = .idle
            $0.confirmation = nil
            $0.notice = TrashNotice(
                title: L10n.Trash.emptied(1),
                reason: L10n.Trash.leftBehind(1),
                kind: .partial,
                sequence: 1
            )
        }
        await store.receive(\.loadResponse.success) { $0.items = [] }
    }

    @Test("An item that reaches the trash while Empty Trash asks is not deleted")
    func emptyLeavesWhatWasNotShown() async {
        let server = LockIsolated([report, notes])
        let store = store(loadedState([report, notes])) {
            $0.filesClient.purgeTrash = { _, ids, _ in
                server.withValue { items in items.removeAll { ids.contains($0.id) } }
                return TrashActionResult(items: ids.map { .init(key: $0, status: .purged) })
            }
            $0.filesClient.fetchTrash = { _ in Self.listing(server.value) }
        }

        await store.send(.emptyTrashButtonTapped) {
            $0.confirmation = .empty([report, notes])
            $0.confirmPhase = .confirming
        }
        server.withValue { $0.append(photos) }
        await store.send(.confirmationConfirmed) { $0.confirmPhase = .running }
        await store.receive(\.emptyResponse.success) {
            $0.confirmPhase = .idle
            $0.confirmation = nil
            $0.notice = TrashNotice(title: L10n.Trash.emptied(2), reason: nil, kind: .success, sequence: 1)
        }
        await store.receive(\.loadResponse.success) { $0.items = [photos] }

        #expect(server.value == [photos])
    }

    @Test("Cancelling the confirmation runs nothing")
    func confirmationDismissed() async {
        let store = store(loadedState([report]))

        await store.send(.deletePermanentlyButtonTapped([report])) {
            $0.confirmation = .purge([report])
            $0.confirmPhase = .confirming
        }
        await store.send(.confirmationDismissed) {
            $0.confirmation = nil
            $0.confirmPhase = .idle
        }
    }

    @Test("Select mode toggles items, picks all, and a tap selects instead of opening")
    func selection() async {
        let store = store(loadedState([report, photos]))

        await store.send(.selectModeToggled) { $0.isSelecting = true }
        await store.send(.itemButtonTapped(photos))
        await store.receive(\.selectionToggled) { $0.selectedIDs = ["t2"] }
        await store.send(.selectAllButtonTapped) { $0.selectedIDs = ["t1", "t2"] }
        await store.send(.selectAllButtonTapped) { $0.selectedIDs = [] }
        await store.send(.selectModeToggled) { $0.isSelecting = false }
    }

    @Test("Restoring a whole folder closes it and the list carries its result and Undo")
    func wholeFolderResultMovesToTheList() async {
        let restored = FileItem(
            name: SampleName.photos,
            path: SampleName.media,
            dateModified: .distantPast,
            size: 0,
            kind: ""
        )
        let notice = TrashNotice(title: L10n.Trash.restored(1), reason: nil, kind: .undoable, sequence: 1)
        var state = loadedState([photos])
        var folder = TrashFolderFeature.State(serverURL: TestHost.serverURL, item: photos)
        folder.restore.notice = notice
        folder.restore.undoable = [restored]
        state.folder = folder
        let store = store(state) { $0.filesClient.fetchTrash = { _ in Self.listing([]) } }

        await store.send(.folder(.presented(.delegate(.restored(isWholeFolder: true))))) {
            $0.folder = nil
            $0.restore.undoable = [restored]
            $0.restore.notice = notice
        }
        await store.receive(.delegate(.restored))
        await store.receive(\.loadResponse.success) { $0.items = [] }
    }
}
