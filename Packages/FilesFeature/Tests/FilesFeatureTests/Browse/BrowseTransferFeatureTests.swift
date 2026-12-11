import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FolderPickerFeature
import Foundation
import Localization
import Testing
import TestUtils

private enum Constants {
    static let incoming = BrowseFixtures.file(TestFile.aText, in: TestFolder.inbox)
    static let existing = BrowseFixtures.file(TestFile.aText, in: TestFolder.docs)
    static let failure = FilesClientError.server(statusCode: 500)

    static func retry(
        to destination: String = TestFolder.archive,
        resolution: BrowseFeature.TransferRetry.Resolution = .ask,
        replacing: [FileItem] = []
    ) -> BrowseFeature.TransferRetry {
        BrowseFeature.TransferRetry(
            items: [incoming],
            destination: destination,
            operation: .copy,
            shouldClearClipboard: false,
            resolution: resolution,
            itemsToReplace: replacing
        )
    }

    static func outcome(to destination: String = TestFolder.archive) -> BrowseFeature.TransferOutcome {
        BrowseFeature.TransferOutcome(
            result: BrowseFixtures.transferResult([incoming], to: destination),
            operation: .copy,
            shouldClearClipboard: false
        )
    }
}

@Suite(.isolatedDependencies)
@MainActor
struct BrowseTransferFeatureTests {
    private func state(
        items: [FileItem] = [],
        inFlight: BrowseFeature.State.InFlightWork = []
    ) -> BrowseTransferFeature.State {
        BrowseTransferFeature.State(
            inFlight: inFlight,
            serverURL: BrowseTestSupport.serverURL,
            directoryPath: TestFolder.docs,
            items: IdentifiedArray(uniqueElements: items)
        )
    }

    private func store(
        _ state: BrowseTransferFeature.State,
        configure: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<BrowseTransferFeature> {
        TestStore(initialState: state) {
            BrowseTransferFeature()
        } withDependencies: {
            configure(&$0)
        }
    }

    @Test("An empty transfer, or one while another runs, is ignored")
    func guardsIgnoreTheRun() async {
        let empty = BrowseFeature.TransferRetry(
            items: [], destination: TestFolder.archive, operation: .copy, shouldClearClipboard: false
        )
        await store(state()).send(.run(empty))
        await store(state(inFlight: .fileAction)).send(.run(Constants.retry()))
    }

    @Test("A destination that is not the open folder is checked on the server before anything moves")
    func otherFolderChecksTheServerFirst() async {
        let store = store(state()) {
            $0.filesClient.browse = { _, path in
                BrowseResult(items: [], access: BrowseTestSupport.fullAccess, path: path)
            }
            $0.filesClient.transferItems = { _, items, destination, _, _ in
                BrowseFixtures.transferResult(items, to: destination)
            }
        }

        await store.send(.run(Constants.retry())) {
            $0.inFlight = .fileAction
            $0.transferProgress = 0
            $0.pendingTransferRetry = Constants.retry()
        }
        await store.receive(\.transferConflictCheckResponse.success) {
            $0.pendingTransferRetry = Constants.retry(resolution: .keepBoth)
        }
        await store.receive(\.transferResponse.success) {
            $0.inFlight = []
            $0.transferProgress = nil
            $0.pendingTransferRetry = nil
        }
        await store.receive(.delegate(.transferred(Constants.outcome(), sources: [Constants.incoming])))
    }

    @Test("A clash found on the server raises the prompt instead of transferring")
    func serverClashRaisesThePrompt() async {
        let clash = BrowseFixtures.file(TestFile.aText, in: TestFolder.archive)
        let store = store(state()) {
            $0.filesClient.browse = { _, path in
                BrowseResult(items: [clash], access: BrowseTestSupport.fullAccess, path: path)
            }
        }

        await store.send(.run(Constants.retry())) {
            $0.inFlight = .fileAction
            $0.transferProgress = 0
            $0.pendingTransferRetry = Constants.retry()
        }
        await store.receive(\.transferConflictCheckResponse.success) {
            $0.inFlight = []
            $0.transferProgress = nil
            $0.transferConflict = BrowseFeature.TransferConflict(retry: Constants.retry(), collidingItems: [clash])
        }
    }

    @Test("A failed check transfers anyway and lets the server number the copies")
    func failedCheckKeepsBoth() async {
        let store = store(state()) {
            $0.filesClient.browse = { _, _ in throw Constants.failure }
            $0.filesClient.transferItems = { _, items, destination, _, _ in
                BrowseFixtures.transferResult(items, to: destination)
            }
        }

        await store.send(.run(Constants.retry())) {
            $0.inFlight = .fileAction
            $0.transferProgress = 0
            $0.pendingTransferRetry = Constants.retry()
        }
        await store.receive(\.transferConflictCheckResponse.failure) {
            $0.pendingTransferRetry = Constants.retry(resolution: .keepBoth)
        }
        await store.receive(\.transferResponse.success) {
            $0.inFlight = []
            $0.transferProgress = nil
            $0.pendingTransferRetry = nil
        }
        await store.receive(\.delegate.transferred)
    }

    @Test("The open folder's own listing answers the check without a request")
    func openFolderChecksLocally() async {
        let store = store(state(items: [Constants.existing])) {
            $0.filesClient.transferItems = { _, items, destination, _, _ in
                BrowseFixtures.transferResult(items, to: destination)
            }
        }
        let landing = Constants.retry(to: TestFolder.docs)

        await store.send(.run(landing)) {
            $0.transferConflict = BrowseFeature.TransferConflict(retry: landing, collidingItems: [Constants.existing])
            $0.pendingTransferRetry = landing
        }
        await store.send(.transferConflictResolved(nil)) {
            $0.transferConflict = nil
            $0.pendingTransferRetry = nil
        }
        await store.send(.run(landing)) {
            $0.transferConflict = BrowseFeature.TransferConflict(retry: landing, collidingItems: [Constants.existing])
            $0.pendingTransferRetry = landing
        }
        await store.send(.transferConflictResolved(.keepBoth)) {
            $0.transferConflict = nil
            $0.inFlight = .fileAction
            $0.transferProgress = 0
            $0.pendingTransferRetry = landing.resolved(.keepBoth)
        }
        await store.receive(\.transferResponse.success) {
            $0.inFlight = []
            $0.transferProgress = nil
            $0.pendingTransferRetry = nil
        }
        await store.receive(\.delegate.transferred)
    }

    @Test("No clash in the open folder goes straight through")
    func openFolderWithoutClashTransfers() async {
        let store = store(state()) {
            $0.filesClient.transferItems = { _, items, destination, _, _ in
                BrowseFixtures.transferResult(items, to: destination)
            }
        }
        let landing = Constants.retry(to: TestFolder.docs)

        await store.send(.run(landing)) {
            $0.inFlight = .fileAction
            $0.transferProgress = 0
            $0.pendingTransferRetry = landing.resolved(.keepBoth)
        }
        await store.receive(\.transferResponse.success) {
            $0.inFlight = []
            $0.transferProgress = nil
            $0.pendingTransferRetry = nil
        }
        await store.receive(\.delegate.transferred)
    }

    @Test("Replace trashes the clashing item first, then transfers onto the freed name")
    func replaceDeletesFirst() async {
        let events = LockIsolated<[String]>([])
        let landing = Constants.retry(to: TestFolder.docs)
        var initial = state(items: [Constants.existing])
        initial.transferConflict = BrowseFeature.TransferConflict(retry: landing, collidingItems: [Constants.existing])
        initial.pendingTransferRetry = landing
        let store = store(initial) {
            $0.filesClient.deleteItems = { _, items, _, _ in
                events.withValue { $0.append("delete \(items.map(\.id))") }
                return DeleteOutcome(items: [.init(path: items[0].id, status: .trashed)])
            }
            $0.filesClient.transferItems = { _, items, destination, _, _ in
                events.withValue { $0.append("transfer") }
                return BrowseFixtures.transferResult(items, to: destination)
            }
        }
        let replacing = landing.resolved(.replace, replacing: [Constants.existing])

        await store.send(.transferConflictResolved(.replace)) {
            $0.transferConflict = nil
            $0.inFlight = .fileAction
            $0.transferProgress = 0
            $0.pendingTransferRetry = replacing
        }
        await store.receive(\.transferResponse.success) {
            $0.inFlight = []
            $0.transferProgress = nil
            $0.pendingTransferRetry = nil
        }
        await store.receive(\.delegate.transferred)
        #expect(events.value == ["delete [\"\(Constants.existing.id)\"]", "transfer"])
    }

    @Test("Replace stops when the trash keeps the clashing item")
    func replaceRefusedByTheTrash() async {
        let landing = Constants.retry(to: TestFolder.docs)
        var initial = state(items: [Constants.existing])
        initial.transferConflict = BrowseFeature.TransferConflict(retry: landing, collidingItems: [Constants.existing])
        let store = store(initial) {
            $0.filesClient.deleteItems = { _, items, _, _ in
                DeleteOutcome(items: [.init(path: items[0].id, status: .kept)])
            }
        }
        let replacing = landing.resolved(.replace, replacing: [Constants.existing])
        let refusal = FilesClientError.serverMessage(
            statusCode: BrowseFeature.Constants.replaceRefusedStatus,
            message: L10n.Trash.replaceKept(Constants.existing.name)
        )

        await store.send(.transferConflictResolved(.replace)) {
            $0.transferConflict = nil
            $0.inFlight = .fileAction
            $0.transferProgress = 0
            $0.pendingTransferRetry = replacing
        }
        await store.receive(\.transferResponse.failure) {
            $0.inFlight = []
            $0.transferProgress = nil
            $0.transferErrorMessage = refusal.userMessage
        }
        await store.receive(.delegate(.failed(refusal)))
    }

    @Test("A resolution with no prompt open does nothing")
    func resolutionWithoutPrompt() async {
        await store(state()).send(.transferConflictResolved(.replace))
    }

    @Test("A failed transfer keeps what Retry needs and reports the error")
    func failureThenRetry() async {
        let calls = LockIsolated(0)
        let landing = Constants.retry(to: TestFolder.docs, resolution: .keepBoth)
        let store = store(state()) {
            $0.filesClient.transferItems = { _, items, destination, _, _ in
                if calls.withValue({ $0 += 1; return $0 }) == 1 {
                    throw Constants.failure
                }
                return BrowseFixtures.transferResult(items, to: destination)
            }
        }

        await store.send(.run(landing)) {
            $0.inFlight = .fileAction
            $0.transferProgress = 0
            $0.pendingTransferRetry = landing
        }
        await store.receive(\.transferResponse.failure) {
            $0.inFlight = []
            $0.transferProgress = nil
            $0.transferErrorMessage = Constants.failure.userMessage
        }
        await store.receive(.delegate(.failed(Constants.failure)))
        await store.send(.retryTransferTapped) {
            $0.inFlight = .fileAction
            $0.transferProgress = 0
            $0.transferErrorMessage = nil
        }
        await store.receive(\.transferResponse.success) {
            $0.inFlight = []
            $0.transferProgress = nil
            $0.pendingTransferRetry = nil
        }
        await store.receive(\.delegate.transferred)
    }

    @Test("Retry with nothing to retry does nothing")
    func retryWithoutPending() async {
        await store(state()).send(.retryTransferTapped)
    }

    @Test("Progress updates the bar")
    func progressUpdates() async {
        await store(state()).send(.transferProgressed(0.4)) { $0.transferProgress = 0.4 }
    }

    @Test("Cancelling a running transfer clears it and asks the screen to read the folder again")
    func cancelRunning() async {
        var initial = state(inFlight: .fileAction)
        initial.transferProgress = 0.3
        initial.pendingTransferRetry = Constants.retry()
        let store = store(initial)

        await store.send(.transferCancelTapped) {
            $0.inFlight = []
            $0.transferProgress = nil
            $0.pendingTransferRetry = nil
        }
        await store.receive(.delegate(.cancelled))
    }

    @Test("Cancel with no transfer running does nothing")
    func cancelIdle() async {
        await store(state()).send(.transferCancelTapped)
    }

    @Test("A cancelled transfer drops its answer")
    func cancelStopsTheEffect() async {
        let gate = AsyncGate()
        let landing = Constants.retry(to: TestFolder.docs, resolution: .keepBoth)
        let store = store(state()) {
            $0.filesClient.transferItems = { _, items, destination, _, _ in
                try await gate.wait()
                return BrowseFixtures.transferResult(items, to: destination)
            }
        }

        await store.send(.run(landing)) {
            $0.inFlight = .fileAction
            $0.transferProgress = 0
            $0.pendingTransferRetry = landing
        }
        await store.send(.transferCancelTapped) {
            $0.inFlight = []
            $0.transferProgress = nil
            $0.pendingTransferRetry = nil
        }
        await store.receive(.delegate(.cancelled))
        gate.open()
    }
}
