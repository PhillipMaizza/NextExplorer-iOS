import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

private enum Constants {
    static let incoming = BrowseFixtures.file(TestFile.aText, in: TestFolder.inbox)
    static let failure = FilesClientError.server(statusCode: 500)
    static let retry = BrowseFeature.TransferRetry(
        items: [incoming],
        destination: TestFolder.archive,
        operation: .copy,
        shouldClearClipboard: false,
        resolution: .keepBoth
    )
}

@Suite(.isolatedDependencies)
@MainActor
struct BrowseTransferGuardsTests {
    private func store(
        _ phase: BrowseFeature.TransferPhase = .idle,
        configure: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<BrowseTransferFeature> {
        var state = BrowseTransferFeature.State(serverURL: BrowseTestSupport.serverURL, directoryPath: TestFolder.docs)
        state.phase = phase
        return TestStore(initialState: state) {
            BrowseTransferFeature()
        } withDependencies: {
            configure(&$0)
        }
    }

    @Test("A name clash answer with no transfer waiting does nothing")
    func checkAnswerWithoutTransfer() async {
        await store().send(.transferConflictCheckResponse(.success([])))
    }

    @Test("Perform starts the transfer even while a file action is in flight, unlike run")
    func performIgnoresInFlight() async {
        var state = BrowseTransferFeature.State(serverURL: BrowseTestSupport.serverURL, directoryPath: TestFolder.docs)
        state.phase = .running(Constants.retry, progress: 0.5)
        let store = TestStore(initialState: state) {
            BrowseTransferFeature()
        } withDependencies: {
            $0.filesClient.transferItems = { _, items, destination, _, _ in
                BrowseFixtures.transferResult(items, to: destination)
            }
        }

        await store.send(.run(Constants.retry, onScreen: [], screenWork: .fileAction))
        await store.send(.perform(Constants.retry)) {
            $0.phase = .running(Constants.retry, progress: 0)
        }
        await store.receive(\.transferResponse.success) {
            $0.phase = .idle
        }
        await store.receive(\.delegate.transferred) {
            $0.transferSuccessMessage = L10n.Browse.transferCopiedTo(1, TestFolder.archive)
        }
    }

    @Test("Cancel is ignored while a prompt or a failure is showing", arguments: [
        BrowseFeature.TransferPhase.failed(Constants.retry),
        .conflict(BrowseFeature.TransferConflict(retry: Constants.retry, collidingItems: [Constants.incoming])),
    ])
    func cancelOutsideARun(phase: BrowseFeature.TransferPhase) async {
        await store(phase).send(.transferCancelButtonTapped)
    }

    @Test("Replace with nothing to replace skips the trash and just transfers")
    func replaceWithoutItems() async {
        let retry = BrowseFeature.TransferRetry(
            items: [Constants.incoming],
            destination: TestFolder.archive,
            operation: .move,
            shouldClearClipboard: false,
            resolution: .replace
        )
        let store = store {
            $0.filesClient.transferItems = { _, items, destination, _, _ in
                BrowseFixtures.transferResult(items, to: destination)
            }
        }

        await store.send(.run(retry, onScreen: [], screenWork: [])) {
            $0.phase = .running(retry, progress: 0)
        }
        await store.receive(\.transferResponse.success) {
            $0.phase = .idle
        }
        await store.receive(\.delegate.transferred) {
            $0.transferSuccessMessage = L10n.Browse.transferMovedTo(1, TestFolder.archive)
        }
    }

    @Test("An answer arriving with no transfer on record is reported without a retry to keep")
    func answersWithoutARetry() async {
        let store = store()

        await store.send(.transferResponse(.failure(Constants.failure))) {
            $0.transferErrorMessage = Constants.failure.message(titled: L10n.Error.transferFailed)
        }
        await store.receive(.delegate(.failed(Constants.failure)))
    }
}
