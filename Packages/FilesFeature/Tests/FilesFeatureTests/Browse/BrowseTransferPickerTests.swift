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
}

@Suite(.isolatedDependencies)
@MainActor
struct BrowseTransferPickerTests {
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

    @Test("Confirming the picker runs the copy or move it was opened for", arguments: [true, false])
    func pickerConfirms(isCopy: Bool) async {
        var initial = state()
        initial.destinationPicker = DestinationPickerFeature.State(
            serverURL: BrowseTestSupport.serverURL,
            items: [Constants.incoming],
            isCopy: isCopy
        )
        let operation: TransferOperation = isCopy ? .copy : .move
        let store = store(initial) {
            $0.filesClient.browse = { _, path in
                BrowseResult(items: [], access: BrowseTestSupport.fullAccess, path: path)
            }
            $0.filesClient.transferItems = { _, items, destination, _, _ in
                BrowseFixtures.transferResult(items, to: destination)
            }
        }
        let retry = BrowseFeature.TransferRetry(
            items: [Constants.incoming],
            destination: TestFolder.archive,
            operation: operation,
            shouldClearClipboard: false
        )

        await store.send(.destinationPicker(.presented(.delegate(.confirmed(destination: TestFolder.archive))))) {
            $0.destinationPicker = nil
            $0.inFlight = .fileAction
            $0.transferProgress = 0
            $0.pendingTransferRetry = retry
        }
        await store.receive(\.transferConflictCheckResponse.success) {
            $0.pendingTransferRetry = retry.resolved(.keepBoth)
        }
        await store.receive(\.transferResponse.success) {
            $0.inFlight = []
            $0.transferProgress = nil
            $0.pendingTransferRetry = nil
        }
        await store.receive(\.delegate.transferred)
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
