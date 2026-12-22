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
struct BrowseDeleteToTrashTests {
    private enum Constants {
        static let retentionDays = 30
        static let tooLargeSize: Int64 = 3_000_000_000
        static let budget: Int64 = 2_000_000_000
    }

    private let photo = BrowseFixtures.file(SampleName.vacationJPG, in: TestFolder.docs)
    private let notes = BrowseFixtures.file(TestFile.aText, in: TestFolder.docs)

    private var allToTrash: DeleteImpact {
        DeleteImpact(shareCount: 1, trash: .init(isEnabled: true, retentionDays: Constants.retentionDays, items: [
            .init(path: photo.id, isTrashBound: true, shareCount: 1),
        ]))
    }

    private var mixed: DeleteImpact {
        DeleteImpact(shareCount: 0, trash: .init(isEnabled: true, retentionDays: Constants.retentionDays, items: [
            .init(path: photo.id, isTrashBound: true),
            .init(path: notes.id, isTrashBound: false, reason: .otherDevice),
        ]))
    }

    // MARK: Confirmation copy

    @Test("A plan that sends the item to the trash says how long the trash keeps it and how its links behave")
    func copyForTheTrash() {
        let message = BrowseDeleteCopy.message(.loaded(allToTrash))

        #expect(message == [
            L10n.Trash.deleteMessage(Constants.retentionDays),
            L10n.Trash.deleteLinkedShares(1),
        ].joined(separator: "\n\n"))
    }

    @Test("A mixed plan counts what skips the trash and says why")
    func copyForAMixedPlan() {
        let message = BrowseDeleteCopy.message(.loaded(mixed))

        #expect(message == [
            L10n.Trash.deleteMessage(Constants.retentionDays),
            L10n.Trash.deleteSomePermanent(1),
            L10n.Trash.reasonOtherDevice,
        ].joined(separator: "\n\n"))
    }

    @Test("Without a trash plan, while checking or after a failed check, the copy warns it cannot be undone")
    func copyWithoutATrash() {
        #expect(BrowseDeleteCopy.message(.checking) == L10n.Browse.deleteMessage)
        #expect(BrowseDeleteCopy.message(.loaded(DeleteImpact(shareCount: 0))) == L10n.Browse.deleteMessage)
        #expect(BrowseDeleteCopy.message(.unavailable)
            == L10n.Browse.deleteMessage + "\n\n" + L10n.Browse.deleteLinkedSharesUnavailable)
    }

    @Test("A switched off trash adds no reason line: the warning already says it is for good")
    func copyWithTheTrashOff() {
        let impact = DeleteImpact(
            shareCount: 0,
            trash: .init(isEnabled: false, retentionDays: Constants.retentionDays, items: [
                .init(path: photo.id, isTrashBound: false, reason: .disabled),
            ])
        )
        #expect(BrowseDeleteCopy.message(.loaded(impact)) == L10n.Browse.deleteMessage)
    }

    @Test("Only a delete that goes to the trash whole can be undone")
    func reversibleDeletes() {
        #expect(BrowseDeleteCopy.isReversible(.loaded(allToTrash)))
        #expect(!BrowseDeleteCopy.isReversible(.loaded(mixed)))
        #expect(!BrowseDeleteCopy.isReversible(.loaded(DeleteImpact(shareCount: 0))))
        #expect(!BrowseDeleteCopy.isReversible(.checking))
        #expect(!BrowseDeleteCopy.isReversible(.unavailable))
    }

    @Test("Deleting for good is red wherever it is offered, also when some items skip the trash")
    func deleteRoles() {
        #expect(BrowseDeleteCopy.role(.loaded(allToTrash)) == .reversible)
        #expect(BrowseDeleteCopy.role(.loaded(mixed)) == .destructiveEitherWay)
        #expect(BrowseDeleteCopy.role(.loaded(DeleteImpact(shareCount: 0))) == .destructive)
        #expect(BrowseDeleteCopy.role(.checking) == .destructive)
    }

    // MARK: Delete

    @Test("Moving to the trash removes the row, writes the listing through and announces the trash")
    func moveToTrash() async throws {
        let cache = DirectoryCacheStore.inMemory()
        var state = BrowseFixtures.loadedState(TestFolder.docs, items: [photo, notes])
        state.delete.phase = .confirming(.item(photo), .loaded(allToTrash))
        let asked = LockIsolated<[Bool]>([])
        let store = BrowseFixtures.store(state) {
            $0.directoryCacheStore = cache
            $0.filesClient.deleteItems = { _, _, permanent, _ in
                asked.withValue { $0.append(permanent) }
                return DeleteOutcome(items: [.init(path: "Docs/photo", status: .trashed)])
            }
        }

        await store.send(.delete(.deleteConfirmed(permanent: false))) {
            $0.isPerformingFileAction = true
            $0.delete.phase = .idle
            $0.delete.inFlight.insert(.fileAction)
        }
        await store.receive(\.delete.deleteResponse.success) {
            $0.isPerformingFileAction = false
            $0.delete.inFlight.remove(.fileAction)
        }
        await store.receive(\.delete.delegate.deleted) {
            $0.items = [notes]
            $0.trashNotice = .init(count: 1, sequence: 1)
            $0.toast.raise(.movedToTrash(count: 1, canUndo: false))
        }
        await store.receive(\.delegate.contentsChanged)
        await store.receive(.delegate(.removed))
        #expect(asked.value == [false])
        let cached = try #require(cache.read(serverURL: BrowseTestSupport.serverURL, path: TestFolder.docs))
        #expect(cached.items.map(\.name) == [TestFile.aText])
    }

    @Test("Delete Permanently asks the server for a permanent delete")
    func deletePermanently() async {
        var state = BrowseFixtures.state(items: [photo])
        state.delete.phase = .confirming(.item(photo), .idle)
        let asked = LockIsolated<[Bool]>([])
        let store = BrowseFixtures.store(state) {
            $0.filesClient.deleteItems = { _, _, permanent, _ in
                asked.withValue { $0.append(permanent) }
                return DeleteOutcome(items: [.init(path: "Docs/photo", status: .deleted)])
            }
        }

        await store.send(.delete(.deleteConfirmed(permanent: true))) {
            $0.isPerformingFileAction = true
            $0.delete.phase = .idle
            $0.delete.inFlight.insert(.fileAction)
        }
        await store.receive(\.delete.deleteResponse.success) {
            $0.isPerformingFileAction = false
            $0.delete.inFlight.remove(.fileAction)
        }
        await store.receive(\.delete.delegate.deleted) {
            $0.items = []
        }
        await store.receive(\.delegate.contentsChanged)
        await store.receive(.delegate(.removed))
        #expect(asked.value == [true])
    }

    func keptThenPermanentAnswer(calls: LockIsolated<[Bool]>) -> @Sendable ([FileItem], Bool) -> DeleteOutcome {
        let photoID = photo.id
        return { items, permanent in
            calls.withValue { $0.append(permanent) }
            if permanent {
                return DeleteOutcome(items: items.map { .init(path: $0.id, status: .deleted) })
            }
            // Answers come in the order asked: pair them with the request the reducer built.
            return DeleteOutcome(items: items.map {
                $0.id == photoID
                    ? .init(
                        path: $0.id,
                        status: .kept,
                        reason: .tooLarge,
                        size: Constants.tooLargeSize,
                        budgetBytes: Constants.budget
                    )
                    : .init(path: $0.id, status: .trashed)
            })
        }
    }

    private var keptPhoto: BrowseFeature.KeptDelete {
        BrowseFeature.KeptDelete(
            item: photo,
            reason: .tooLarge,
            size: Constants.tooLargeSize,
            budgetBytes: Constants.budget
        )
    }

    @Test("An item the trash refused stays listed, and agreeing deletes it for good")
    func keptItemThenPermanentDelete() async {
        var state = BrowseFixtures.state(items: [photo, notes])
        state.selectedItemIDs = [photo.id, notes.id]
        state.isSelecting = true
        state.delete.phase = .confirming(.selection(state.selectedItems), .unavailable)
        let calls = LockIsolated<[Bool]>([])
        let answer = keptThenPermanentAnswer(calls: calls)
        let store = BrowseFixtures.store(state) {
            $0.filesClient.deleteItems = { _, items, permanent, _ in answer(items, permanent) }
        }

        await store.send(.bulkDeleteConfirmed(permanent: false))
        await store.receive(\.delete.bulkDeleteConfirmed) {
            $0.isBulkActionInFlight = true
            $0.delete.phase = .idle
            $0.delete.inFlight.insert(.bulkAction)
            $0.delete.bulkDeleteProgress = 0
        }
        await store.receive(\.delete.bulkDeleteResponse.success) {
            $0.isBulkActionInFlight = false
            $0.delete.inFlight.remove(.bulkAction)
            $0.delete.bulkDeleteProgress = nil
        }
        await store.receive(\.delete.delegate.bulkDeleted) {
            $0.isSelecting = false
            $0.selectedItemIDs = []
            $0.items = [photo]
            $0.delete.keptDeletes = [keptPhoto]
            $0.trashNotice = .init(count: 1, sequence: 1)
            $0.toast.raise(.movedToTrash(count: 1, canUndo: false))
        }
        await store.receive(\.delegate.contentsChanged)
        await agreeToDeleteKeptForGood(store)
        #expect(calls.value == [false, true])
    }

    private func agreeToDeleteKeptForGood(_ store: TestStoreOf<BrowseFeature>) async {
        await store.send(.keptDeletePermanentlyConfirmed)
        await store.receive(\.delete.keptDeletePermanentlyConfirmed) {
            $0.isPerformingFileAction = true
            $0.delete.keptDeletes = []
            $0.delete.inFlight.insert(.fileAction)
        }
        await store.receive(\.delete.deleteResponse.success) {
            $0.isPerformingFileAction = false
            $0.delete.inFlight.remove(.fileAction)
        }
        await store.receive(\.delete.delegate.deleted) {
            $0.items = []
        }
        await store.receive(\.delegate.contentsChanged)
        await store.receive(.delegate(.removed))
    }

    @Test("Bulk Delete Permanently sends the permanent flag")
    func bulkDeletePermanently() async {
        var state = BrowseFixtures.state(items: [photo])
        state.selectedItemIDs = [photo.id]
        state.isSelecting = true
        state.delete.phase = .confirming(.selection(state.selectedItems), .idle)
        let asked = LockIsolated<[Bool]>([])
        let store = BrowseFixtures.store(state) {
            $0.filesClient.deleteItems = { _, _, permanent, _ in
                asked.withValue { $0.append(permanent) }
                return DeleteOutcome()
            }
        }

        await store.send(.bulkDeleteConfirmed(permanent: true))
        await store.receive(\.delete.bulkDeleteConfirmed) {
            $0.isBulkActionInFlight = true
            $0.delete.phase = .idle
            $0.delete.inFlight.insert(.bulkAction)
            $0.delete.bulkDeleteProgress = 0
        }
        await store.receive(\.delete.bulkDeleteResponse.success) {
            $0.isBulkActionInFlight = false
            $0.delete.inFlight.remove(.bulkAction)
            $0.delete.bulkDeleteProgress = nil
        }
        await store.receive(\.delete.delegate.bulkDeleted) {
            $0.isSelecting = false
            $0.selectedItemIDs = []
            $0.items = []
        }
        await store.receive(\.delegate.contentsChanged)
        #expect(asked.value == [true])
    }

    @Test("A second trash delete shows its toast again")
    func noticeRepeats() async {
        var state = BrowseFixtures.state(items: [notes])
        state.trashNotice = .init(count: 1, sequence: 4)
        state.delete.phase = .confirming(.item(notes), .idle)
        let store = BrowseFixtures.store(state) {
            $0.filesClient.deleteItems = { _, items, _, _ in DeleteOutcome(items: items.map { .init(
                path: $0.id,
                status: .trashed
            ) }) }
        }

        await store.send(.delete(.deleteConfirmed(permanent: false))) {
            $0.isPerformingFileAction = true
            $0.delete.phase = .idle
            $0.delete.inFlight.insert(.fileAction)
        }
        await store.receive(\.delete.deleteResponse.success) {
            $0.isPerformingFileAction = false
            $0.delete.inFlight.remove(.fileAction)
        }
        await store.receive(\.delete.delegate.deleted) {
            $0.items = []
            $0.trashNotice = .init(count: 1, sequence: 5)
            $0.toast.raise(.movedToTrash(count: 1, canUndo: false))
        }
        await store.receive(\.delegate.contentsChanged)
        await store.receive(.delegate(.removed))
    }

    @Test("The Trash row and Open Trash ask the tab to open the trash")
    func openTrash() async {
        let store = BrowseFixtures.store()

        await store.send(.trashButtonTapped)
        await store.receive(.delegate(.openTrashButtonTapped))
    }

    @Test("Features with a trash section offer the Trash row; an older server does not")
    func trashAvailability() async {
        let store = BrowseFixtures.store {
            $0.jsonCacheStore = .inMemory()
        }

        await store.send(.serverFeaturesResponse(ServerFeatures(trash: TrashAvailability(
            isEnabled: true,
            retentionDays: 30
        )))) {
            $0.isTrashAvailable = true
        }
        await store.receive(\.folderSizes.modeAdopted)
        await store.send(.serverFeaturesResponse(ServerFeatures())) {
            $0.isTrashAvailable = false
        }
        await store.receive(\.folderSizes.modeAdopted)
    }
}
