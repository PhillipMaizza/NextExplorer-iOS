import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

private enum Constants {
    static let photo = BrowseFixtures.file(SampleName.vacationJPG, in: TestFolder.docs)
    static let notes = BrowseFixtures.file(TestFile.aText, in: TestFolder.docs)
    static let twoShares = DeleteImpact(shareCount: 2)
    static let selection = [photo, notes]
    static let keptPhoto = BrowseFeature.KeptDelete(item: photo, reason: .tooLarge, size: nil, budgetBytes: nil)

    static func deleted(_ items: [FileItem]) -> DeleteOutcome {
        DeleteOutcome(items: items.map { .init(path: $0.id, status: .deleted) })
    }
}

@Suite(.isolatedDependencies)
@MainActor
struct BrowseDeleteFeatureTests {
    private func state(_ phase: BrowseDeleteFeature.Phase = .idle) -> BrowseDeleteFeature.State {
        BrowseDeleteFeature.State(
            phase: phase,
            serverURL: BrowseTestSupport.serverURL,
            directoryPath: TestFolder.docs
        )
    }

    @Test(
        "The share check lands in the open confirmation, or marks it unavailable",
        arguments: [
            (
                Result<DeleteImpact, FilesClientError>.success(Constants.twoShares),
                BrowseFeature.DeleteImpactCheck.loaded(Constants.twoShares)
            ),
            (.failure(.offline), .unavailable),
        ]
    )
    func impactCheckLands(
        answer: Result<DeleteImpact, FilesClientError>,
        check: BrowseFeature.DeleteImpactCheck
    ) async {
        let store = TestStore(initialState: state(.confirming(.selection(Constants.selection), .checking))) {
            BrowseDeleteFeature()
        }

        await store.send(.deleteImpactResponse(answer)) {
            $0.phase = .confirming(.selection(Constants.selection), check)
        }
    }

    @Test("A share check that lands after the confirmation closed opens nothing")
    func lateImpactCheckIsDropped() async {
        let store = TestStore(initialState: state()) {
            BrowseDeleteFeature()
        }

        await store.send(.deleteImpactResponse(.success(Constants.twoShares)))
    }

    @Test("Confirming deletes the item and hands the result to the screen")
    func confirmDeletesAndReportsUp() async {
        let permanent = LockIsolated<[Bool]>([])
        let store = TestStore(initialState: state(.confirming(.item(Constants.photo), .loaded(Constants.twoShares)))) {
            BrowseDeleteFeature()
        } withDependencies: {
            $0.filesClient.deleteItems = { _, items, isPermanent, _ in
                permanent.withValue { $0.append(isPermanent) }
                return Constants.deleted(items)
            }
        }

        await store.send(.deletePermanentlyConfirmed) {
            $0.phase = .idle
            $0.inFlight = .fileAction
        }
        await store.receive(\.deleteResponse.success) {
            $0.inFlight = []
        }
        await store.receive(.delegate(.deleted(BrowseFeature.DeleteResult(removedIDs: [Constants.photo.id]))))
        #expect(permanent.value == [true])
    }

    @Test("Agreeing to the kept prompt deletes those items for good")
    func keptItemsDeletedForGood() async {
        var initial = state()
        initial.keptDeletes = [Constants.keptPhoto]
        let permanent = LockIsolated<[Bool]>([])
        let store = TestStore(initialState: initial) {
            BrowseDeleteFeature()
        } withDependencies: {
            $0.filesClient.deleteItems = { _, items, isPermanent, _ in
                permanent.withValue { $0.append(isPermanent) }
                return Constants.deleted(items)
            }
        }

        await store.send(.keptDeletePermanentlyConfirmed(screenWork: [])) {
            $0.keptDeletes = []
            $0.inFlight = .fileAction
        }
        await store.receive(\.deleteResponse.success) {
            $0.inFlight = []
        }
        await store.receive(.delegate(.deleted(BrowseFeature.DeleteResult(removedIDs: [Constants.photo.id]))))
        #expect(permanent.value == [true])
    }

    @Test("Leaving the kept prompt deletes nothing")
    func keptPromptDismissed() async {
        var initial = state()
        initial.keptDeletes = [Constants.keptPhoto]
        let store = TestStore(initialState: initial) {
            BrowseDeleteFeature()
        }

        await store.send(.keptDeleteDismissed) {
            $0.keptDeletes = []
        }
    }

    @Test("A bulk delete clears its progress and hands the result to the screen")
    func bulkDeleteReportsUp() async {
        let store = TestStore(initialState: state(.confirming(
            .selection(Constants.selection),
            .loaded(Constants.twoShares)
        ))) {
            BrowseDeleteFeature()
        } withDependencies: {
            $0.filesClient.deleteItems = { _, items, _, _ in Constants.deleted(items) }
        }

        await store.send(.bulkDeleteConfirmed(screenWork: [])) {
            $0.phase = .idle
            $0.inFlight = .bulkAction
            $0.bulkDeleteProgress = 0
        }
        await store.receive(\.bulkDeleteResponse.success) {
            $0.inFlight = []
            $0.bulkDeleteProgress = nil
        }
        await store.receive(.delegate(.bulkDeleted(
            BrowseFeature.DeleteResult(removedIDs: [Constants.photo.id, Constants.notes.id])
        )))
    }

    @Test("A bulk confirm with no confirmation open deletes nothing", arguments: [false, true])
    func bulkConfirmWithoutPrompt(permanent: Bool) async {
        let store = TestStore(initialState: state()) {
            BrowseDeleteFeature()
        }

        await store.send(
            permanent
                ? .bulkDeletePermanentlyConfirmed(screenWork: [])
                : .bulkDeleteConfirmed(screenWork: [])
        )
    }

    @Test("A failed bulk delete clears its progress and hands the error to the screen")
    func bulkDeleteFailureReportsUp() async {
        let store = TestStore(initialState: state(.confirming(
            .selection(Constants.selection),
            .loaded(Constants.twoShares)
        ))) {
            BrowseDeleteFeature()
        } withDependencies: {
            $0.filesClient.deleteItems = { _, _, _, _ in throw FilesClientError.offline }
        }

        await store.send(.bulkDeleteConfirmed(screenWork: [])) {
            $0.phase = .idle
            $0.inFlight = .bulkAction
            $0.bulkDeleteProgress = 0
        }
        await store.receive(\.bulkDeleteResponse.failure) {
            $0.inFlight = []
            $0.bulkDeleteProgress = nil
        }
        await store.receive(.delegate(.failed(.offline)))
    }
}
