import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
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
    private func state(_ phase: BrowseFeature.TransferPhase = .idle) -> BrowseTransferFeature.State {
        var state = BrowseTransferFeature.State(serverURL: BrowseTestSupport.serverURL, directoryPath: TestFolder.docs)
        state.phase = phase
        return state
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

    private func receiveLandedOnScreen(_ store: TestStoreOf<BrowseTransferFeature>) async {
        #if os(macOS)
            await store.receive(\.delegate.transferred)
        #elseif os(iOS)
            await store.receive(\.delegate.transferred) {
                $0.transferSuccessMessage = L10n.Browse.transferCopiedTo(1, TestFolder.docs)
            }
        #endif
    }

    @Test("An empty transfer, or one while another runs, is ignored")
    func guardsIgnoreTheRun() async {
        let empty = BrowseFeature.TransferRetry(
            items: [], destination: TestFolder.archive, operation: .copy, shouldClearClipboard: false
        )
        await store(state()).send(.run(empty, onScreen: [], screenWork: []))
        await store(state()).send(.run(Constants.retry(), onScreen: [], screenWork: .fileAction))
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

        await store.send(.run(Constants.retry(), onScreen: [], screenWork: [])) {
            $0.phase = .running(Constants.retry(), progress: 0)
        }
        await store.receive(\.transferConflictCheckResponse.success) {
            $0.phase = .running(Constants.retry(resolution: .keepBoth), progress: 0)
        }
        await store.receive(\.transferResponse.success) {
            $0.phase = .idle
        }
        await store.receive(.delegate(.transferred(Constants.outcome(), sources: [Constants.incoming]))) {
            $0.transferSuccessMessage = L10n.Browse.transferCopiedTo(1, TestFolder.archive)
        }
    }

    @Test("A clash found on the server raises the prompt instead of transferring")
    func serverClashRaisesThePrompt() async {
        let clash = BrowseFixtures.file(TestFile.aText, in: TestFolder.archive)
        let store = store(state()) {
            $0.filesClient.browse = { _, path in
                BrowseResult(items: [clash], access: BrowseTestSupport.fullAccess, path: path)
            }
        }

        await store.send(.run(Constants.retry(), onScreen: [], screenWork: [])) {
            $0.phase = .running(Constants.retry(), progress: 0)
        }
        await store.receive(\.transferConflictCheckResponse.success) {
            $0.phase = .conflict(BrowseFeature.TransferConflict(retry: Constants.retry(), collidingItems: [clash]))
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

        await store.send(.run(Constants.retry(), onScreen: [], screenWork: [])) {
            $0.phase = .running(Constants.retry(), progress: 0)
        }
        await store.receive(\.transferConflictCheckResponse.failure) {
            $0.phase = .running(Constants.retry(resolution: .keepBoth), progress: 0)
        }
        await store.receive(\.transferResponse.success) {
            $0.phase = .idle
        }
        await store.receive(\.delegate.transferred) {
            $0.transferSuccessMessage = L10n.Browse.transferCopiedTo(1, TestFolder.archive)
        }
    }

    @Test("The open folder's own listing answers the check without a request")
    func openFolderChecksLocally() async {
        let store = store(state()) {
            $0.filesClient.transferItems = { _, items, destination, _, _ in
                BrowseFixtures.transferResult(items, to: destination)
            }
        }
        let landing = Constants.retry(to: TestFolder.docs)

        await store.send(.run(landing, onScreen: [Constants.existing], screenWork: [])) {
            $0.phase = .conflict(BrowseFeature.TransferConflict(retry: landing, collidingItems: [Constants.existing]))
        }
        await store.send(.transferConflictResolved(nil)) {
            $0.phase = .idle
        }
        await store.send(.run(landing, onScreen: [Constants.existing], screenWork: [])) {
            $0.phase = .conflict(BrowseFeature.TransferConflict(retry: landing, collidingItems: [Constants.existing]))
        }
        await store.send(.transferConflictResolved(.keepBoth)) {
            $0.phase = .running(landing.resolved(.keepBoth), progress: 0)
        }
        await store.receive(\.transferResponse.success) {
            $0.phase = .idle
        }
        await receiveLandedOnScreen(store)
    }

    @Test("No clash in the open folder goes straight through")
    func openFolderWithoutClashTransfers() async {
        let store = store(state()) {
            $0.filesClient.transferItems = { _, items, destination, _, _ in
                BrowseFixtures.transferResult(items, to: destination)
            }
        }
        let landing = Constants.retry(to: TestFolder.docs)

        await store.send(.run(landing, onScreen: [], screenWork: [])) {
            $0.phase = .running(landing.resolved(.keepBoth), progress: 0)
        }
        await store.receive(\.transferResponse.success) {
            $0.phase = .idle
        }
        await receiveLandedOnScreen(store)
    }

    @Test("Replace trashes the clashing item first, then transfers onto the freed name")
    func replaceDeletesFirst() async {
        let events = LockIsolated<[String]>([])
        let landing = Constants.retry(to: TestFolder.docs)
        let initial = state(.conflict(BrowseFeature.TransferConflict(
            retry: landing,
            collidingItems: [Constants.existing]
        )))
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
            $0.phase = .running(replacing, progress: 0)
        }
        await store.receive(\.transferResponse.success) {
            $0.phase = .idle
        }
        await receiveLandedOnScreen(store)
        #expect(events.value == ["delete [\"\(Constants.existing.id)\"]", "transfer"])
    }

    @Test("Replace stops when the trash keeps the clashing item")
    func replaceRefusedByTheTrash() async {
        let landing = Constants.retry(to: TestFolder.docs)
        let initial = state(.conflict(BrowseFeature.TransferConflict(
            retry: landing,
            collidingItems: [Constants.existing]
        )))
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
            $0.phase = .running(replacing, progress: 0)
        }
        await store.receive(\.transferResponse.failure) {
            $0.phase = .failed(replacing)
            $0.transferErrorMessage = refusal.message(titled: L10n.Error.transferFailed)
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

        await store.send(.run(landing, onScreen: [], screenWork: [])) {
            $0.phase = .running(landing, progress: 0)
        }
        await store.receive(\.transferResponse.failure) {
            $0.phase = .failed(landing)
            $0.transferErrorMessage = Constants.failure.message(titled: L10n.Error.transferFailed)
        }
        await store.receive(.delegate(.failed(Constants.failure)))
        await store.send(.run(landing, onScreen: [], screenWork: [])) {
            $0.phase = .running(landing, progress: 0)
            $0.transferErrorMessage = nil
        }
        await store.receive(\.transferResponse.success) {
            $0.phase = .idle
        }
        await receiveLandedOnScreen(store)
    }

    @Test("Progress updates the bar")
    func progressUpdates() async {
        await store(state(.running(Constants.retry(), progress: 0)))
            .send(.transferProgressed(0.4)) { $0.phase = .running(
                Constants.retry(),
                progress: 0.4
            ) }
        await store(state()).send(.transferProgressed(0.4))
    }

    @Test("Cancelling a running transfer clears it and asks the screen to read the folder again")
    func cancelRunning() async {
        let store = store(state(.running(Constants.retry(), progress: 0.3)))

        await store.send(.transferCancelButtonTapped) {
            $0.phase = .idle
        }
        await store.receive(.delegate(.cancelled))
    }

    @Test("Cancel with no transfer running does nothing")
    func cancelIdle() async {
        await store(state()).send(.transferCancelButtonTapped)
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

        await store.send(.run(landing, onScreen: [], screenWork: [])) {
            $0.phase = .running(landing, progress: 0)
        }
        await store.send(.transferCancelButtonTapped) {
            $0.phase = .idle
        }
        await store.receive(.delegate(.cancelled))
        gate.open()
    }
}
