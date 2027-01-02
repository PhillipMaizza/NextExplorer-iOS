import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

private enum Constants {
    static let photo = BrowseFixtures.file(SampleName.vacationJPG, in: TestFolder.docs)
    static let notes = BrowseFixtures.file(TestFile.aText, in: TestFolder.docs)
    static let noShares = DeleteImpact(shareCount: 0)
    static let keptPhoto = BrowseFeature.KeptDelete(item: photo, reason: .tooLarge, size: nil, budgetBytes: nil)

    static func deleted(_ items: [FileItem]) -> DeleteOutcome {
        DeleteOutcome(items: items.map { .init(path: $0.id, status: .deleted) })
    }
}

@Suite(.isolatedDependencies)
@MainActor
struct BrowseDeleteRequestTests {
    private func store(
        _ phase: BrowseDeleteFeature.Phase = .idle,
        configure: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<BrowseDeleteFeature> {
        var state = BrowseDeleteFeature.State(serverURL: BrowseTestSupport.serverURL, directoryPath: TestFolder.docs)
        state.phase = phase
        return TestStore(initialState: state) {
            BrowseDeleteFeature()
        } withDependencies: {
            configure(&$0)
        }
    }

    @Test("A delete request opens the confirmation and checks the shares of exactly its items", arguments: [
        BrowseDeleteFeature.Target.item(Constants.photo),
        .selection([Constants.photo, Constants.notes]),
    ])
    func requestChecksItsItems(target: BrowseDeleteFeature.Target) async {
        let checked = LockIsolated<[[FileItem.ID]]>([])
        let store = store {
            $0.filesClient.deleteImpact = { _, items in
                checked.withValue { $0.append(items.map(\.id)) }
                return Constants.noShares
            }
        }

        await store.send(.deleteRequested(target)) {
            $0.phase = .confirming(target, .checking)
        }
        await store.receive(\.deleteImpactResponse.success) {
            $0.phase = .confirming(target, .loaded(Constants.noShares))
        }
        let expected = switch target {
        case let .item(item): [item.id]
        case let .selection(items): items.map(\.id)
        }
        #expect(checked.value == [expected])
    }

    @Test("A request with nothing selected opens the confirmation without a check")
    func emptyRequestSkipsTheCheck() async {
        await store().send(.deleteRequested(.selection([]))) {
            $0.phase = .confirming(.selection([]), .checking)
        }
    }

    @Test("Cancelling while the shares are checked closes the confirmation and drops the answer")
    func cancelDropsTheCheck() async {
        let gate = AsyncGate()
        let store = store {
            $0.filesClient.deleteImpact = { _, _ in
                try await gate.wait()
                return Constants.noShares
            }
        }

        await store.send(.deleteRequested(.item(Constants.photo))) {
            $0.phase = .confirming(.item(Constants.photo), .checking)
        }
        await store.send(.deleteCancelled) {
            $0.phase = .idle
        }
        gate.open()
    }

    @Test("A confirm from the preview waits for the cover to settle before it deletes")
    func previewConfirmWaitsForTheSettle() async {
        let clock = TestClock()
        let permanent = LockIsolated<[Bool]>([])
        let store = store(.confirming(.item(Constants.photo), .loaded(Constants.noShares))) {
            $0.continuousClock = clock
            $0.filesClient.deleteItems = { _, items, isPermanent, _ in
                permanent.withValue { $0.append(isPermanent) }
                return Constants.deleted(items)
            }
        }

        await store.send(.deleteConfirmedAfterPreview(permanent: true)) {
            $0.deletingIDs = [Constants.photo.id]
            $0.phase = .idle
            $0.inFlight = .fileAction
        }
        #expect(permanent.value.isEmpty)
        await clock.advance(by: .milliseconds(350))
        await store.receive(\.deleteResponse) {
            $0.deletingIDs = []
            $0.inFlight = []
        }
        await store.receive(.delegate(.deleted(BrowseFeature.DeleteResult(removedIDs: [Constants.photo.id]))))
        #expect(permanent.value == [true])
    }

    @Test("A failed delete frees its slot and hands the error to the screen")
    func failedDeleteReportsUp() async {
        let store = store(.confirming(.item(Constants.photo), .unavailable)) {
            $0.filesClient.deleteItems = { _, _, _, _ in throw FilesClientError.offline }
        }

        await store.send(.deleteConfirmed(permanent: false)) {
            $0.deletingIDs = [Constants.photo.id]
            $0.phase = .idle
            $0.inFlight = .fileAction
        }
        await store.receive(\.deleteResponse) {
            $0.deletingIDs = []
            $0.inFlight = []
        }
        await store.receive(.delegate(.failed(.offline)))
    }

    @Test("A bulk delete reports its progress as the server works through the items")
    func bulkDeleteProgresses() async {
        let selection = [Constants.photo, Constants.notes]
        let store = store(.confirming(.selection(selection), .loaded(Constants.noShares))) {
            $0.filesClient.deleteItems = { _, items, _, onProgress in
                onProgress?(0.5)
                return Constants.deleted(items)
            }
        }

        await store.send(.bulkDeleteConfirmed(permanent: false, screenWork: [])) {
            $0.phase = .idle
            $0.inFlight = .bulkAction
            $0.bulkDeleteProgress = 0
        }
        await store.receive(\.bulkDeleteProgressed) {
            $0.bulkDeleteProgress = 0.5
        }
        await store.receive(\.bulkDeleteResponse.success) {
            $0.inFlight = []
            $0.bulkDeleteProgress = nil
        }
        await store.receive(.delegate(.bulkDeleted(BrowseFeature.DeleteResult(removedIDs: selection.map(\.id)))))
    }

    @Test("Stopping a running bulk delete clears its progress and drops its answer")
    func stopEndsTheBulkDelete() async {
        let gate = AsyncGate()
        let selection = [Constants.photo]
        let store = store(.confirming(.selection(selection), .loaded(Constants.noShares))) {
            $0.filesClient.deleteItems = { _, items, _, _ in
                try await gate.wait()
                return Constants.deleted(items)
            }
        }

        await store.send(.bulkDeleteConfirmed(permanent: false, screenWork: [])) {
            $0.phase = .idle
            $0.inFlight = .bulkAction
            $0.bulkDeleteProgress = 0
        }
        await store.send(.bulkDeleteStopped) {
            $0.inFlight = []
            $0.bulkDeleteProgress = nil
        }
        gate.open()
    }

    @Test("Stopping with no bulk delete running does nothing")
    func stopWhileIdle() async {
        await store().send(.bulkDeleteStopped)
    }

    @Test("A bulk confirm while the screen runs bulk work closes the confirmation and deletes nothing")
    func bulkConfirmWhileTheScreenIsBusy() async {
        let store = store(.confirming(.selection([Constants.photo]), .loaded(Constants.noShares)))

        await store.send(.bulkDeleteConfirmed(permanent: true, screenWork: .bulkAction)) {
            $0.phase = .idle
        }
    }

    @Test("Agreeing to the kept prompt while a file action runs closes it and deletes nothing")
    func keptConfirmWhileTheScreenIsBusy() async {
        var state = BrowseDeleteFeature.State(serverURL: BrowseTestSupport.serverURL, directoryPath: TestFolder.docs)
        state.keptDeletes = [Constants.keptPhoto]
        let store = TestStore(initialState: state) {
            BrowseDeleteFeature()
        }

        await store.send(.keptDeletePermanentlyConfirmed(screenWork: .fileAction)) {
            $0.keptDeletes = []
        }
    }

    @Test("The items the trash refused are kept for the follow up prompt", arguments: [false, true])
    func refusedItemsAreKept(isBulk: Bool) async {
        let result = BrowseFeature.DeleteResult(removedIDs: [Constants.notes.id], kept: [Constants.keptPhoto])

        await store().send(isBulk ? .delegate(.bulkDeleted(result)) : .delegate(.deleted(result))) {
            $0.keptDeletes = [Constants.keptPhoto]
        }
    }
}
