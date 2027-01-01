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
}

@Suite(.isolatedDependencies)
@MainActor
struct BrowseTransferPickerTests {
    private func state() -> BrowseTransferFeature.State {
        BrowseTransferFeature.State(serverURL: BrowseTestSupport.serverURL, directoryPath: TestFolder.docs)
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

    @Test("The picker opens for the items, in copy mode when asked")
    func pickerOpens() async {
        let store = store(state())

        await store.send(.pickDestination([Constants.incoming], isCopy: true)) {
            $0.destinationPicker = DestinationPickerFeature.State(
                serverURL: BrowseTestSupport.serverURL,
                items: [Constants.incoming],
                isCopy: true
            )
        }
        await store.send(.destinationPicker(.presented(.delegate(.cancelled)))) { $0.destinationPicker = nil }
        await store.send(.pickDestination([Constants.incoming], isCopy: false)) {
            $0.destinationPicker = DestinationPickerFeature.State(
                serverURL: BrowseTestSupport.serverURL,
                items: [Constants.incoming]
            )
        }
    }

    @Test("Confirming the picker hands the screen the copy or move it was opened for", arguments: [true, false])
    func pickerConfirms(isCopy: Bool) async {
        var initial = state()
        initial.destinationPicker = DestinationPickerFeature.State(
            serverURL: BrowseTestSupport.serverURL,
            items: [Constants.incoming],
            isCopy: isCopy
        )
        let operation: TransferOperation = isCopy ? .copy : .move
        let store = store(initial)
        let retry = BrowseFeature.TransferRetry(
            items: [Constants.incoming],
            destination: TestFolder.archive,
            operation: operation,
            shouldClearClipboard: false
        )

        await store.send(.destinationPicker(.presented(.delegate(.confirmed(destination: TestFolder.archive))))) {
            $0.destinationPicker = nil
        }
        await store.receive(.delegate(.destinationChosen(retry)))
    }

    @Test("A destination chosen while another file action runs closes the picker and transfers nothing")
    func pickerConfirmedWhileBusy() async {
        var initial = BrowseFixtures.state(TestFolder.docs)
        initial.isPerformingFileAction = true
        initial.transfer.destinationPicker = DestinationPickerFeature.State(
            serverURL: BrowseTestSupport.serverURL,
            items: [Constants.incoming]
        )
        let store = BrowseFixtures.store(initial)

        await store
            .send(.transfer(.destinationPicker(.presented(.delegate(.confirmed(destination: TestFolder.archive)))))) {
                $0.transfer.destinationPicker = nil
            }
        await store.receive(\.transfer.delegate.destinationChosen)
    }

    @Test("Retry with nothing to retry does nothing")
    func retryWithoutPending() async {
        await BrowseFixtures.store(BrowseFixtures.state(TestFolder.docs)).send(.retryTransferButtonTapped)
    }

    @Test("Swiping the picker away dismisses it and transfers nothing")
    func pickerDismissed() async {
        var initial = state()
        initial.destinationPicker = DestinationPickerFeature.State(
            serverURL: BrowseTestSupport.serverURL,
            items: [Constants.incoming]
        )
        let store = store(initial)

        await store.send(.destinationPicker(.dismiss)) { $0.destinationPicker = nil }
    }
}
