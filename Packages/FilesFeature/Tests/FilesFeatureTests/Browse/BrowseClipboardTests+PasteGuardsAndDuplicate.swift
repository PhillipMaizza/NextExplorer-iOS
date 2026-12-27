import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

extension BrowseClipboardTests {
    @Test("Retrying a failed paste runs the same transfer again and empties the clipboard on success")
    func retryTransferReRunsTheFailedTransferAndClearsTheClipboardOnSuccess() async {
        let state = makeState()
        state.$clipboard.withLock { $0 = FileClipboard(items: [incoming], operation: .copy) }
        let attempts = LockIsolated(0)
        let gate = AsyncGate()
        let store = BrowseFixtures.store(state) {
            $0.filesClient.transferItems = { _, items, destination, _, _ in
                let attempt = attempts.withValue { value -> Int in
                    value += 1
                    return value
                }
                if attempt == 1 {
                    throw FilesClientError.serverMessage(statusCode: 500, message: TestFailure.nopeSentence)
                }
                try await gate.wait()
                return BrowseFixtures.transferResult(items, to: destination)
            }
        }

        await store.send(.pasteButtonTapped(keepItemsAfterCopy: false))
        await store.receive(\.transfer.run) {
            $0.isPerformingFileAction = true
            $0.transfer.phase = .running(pasteRetry(shouldClearClipboard: true), progress: 0)
        }
        await store.receive(\.transfer.transferResponse.failure) {
            $0.isPerformingFileAction = false
            $0.transfer.phase = .failed(pasteRetry(shouldClearClipboard: true))
            $0.transfer.transferErrorMessage = "\(L10n.Error.transferFailed)\n\(TestFailure.nopeSentence)"
            $0.toast.raise(.transferFailed("\(L10n.Error.transferFailed)\n\(TestFailure.nopeSentence)"))
        }
        await store.receive(\.transfer.delegate.failed)
        await store.send(.retryTransferButtonTapped)
        await store.receive(\.transfer.run) {
            $0.isPerformingFileAction = true
            $0.transfer.phase = .running(pasteRetry(shouldClearClipboard: true), progress: 0)
            $0.transfer.transferErrorMessage = nil
        }
        gate.open()
        await BrowseFixtures.receiveCopyIntoOpenFolder(
            store, listed: [landed], message: L10n.Browse.transferCopied(1), clearsClipboard: true
        )
        #expect(attempts.value == 2)
    }

    @Test(
        "Paste does nothing at the volume root or in a folder that is not writable",
        arguments: [
            (TestPath.root, BrowseFixtures.writableAccess),
            (SampleName.documents, BrowseTestSupport.readOnlyAccess)
        ]
    )
    func pasteIsANoOpWhereNothingCanBeWritten(path: String, access: FileAccess) async {
        let state = makeState(path, access: access)
        state.$clipboard.withLock { $0 = FileClipboard(items: [incoming], operation: .copy) }
        let store = BrowseFixtures.store(state)

        await store.send(.pasteButtonTapped(keepItemsAfterCopy: false))
    }

    @Test("Pasting a folder into a subdirectory of itself does nothing, instead of sending a doomed request")
    func pasteIsANoOpWhenCopyingAFolderIntoASubdirectoryOfItself() async {
        let state = makeState(TestPath.mediaPhotos2024)
        state.$clipboard.withLock { $0 = FileClipboard(
            items: [BrowseFixtures.folder(SampleName.photos, in: SampleName.media)],
            operation: .copy
        ) }
        let store = BrowseFixtures.store(state)

        await store.send(.pasteButtonTapped(keepItemsAfterCopy: false))
    }

    @Test(
        "Duplicate copies the selection into its own folder and lets the server number the copy, busy or not",
        arguments: [false, true]
    )
    func duplicateCopiesTheSelectionIntoItsOwnFolderLettingTheServerRename(anotherFileActionRuns: Bool) async {
        let original = BrowseFixtures.file(TestFile.aText, in: SampleName.documents)
        var state = makeState()
        state.items = [original]
        state.selectedItemIDs = [original.id]
        state.isPerformingFileAction = anotherFileActionRuns
        let gate = AsyncGate()
        let requests = LockIsolated<[String]>([])
        let store = BrowseFixtures.store(state) {
            $0.filesClient.transferItems = { _, items, destination, operation, _ in
                requests
                    .withValue {
                        $0.append("\(items.map(\.id).joined(separator: ",")) to \(destination) as \(operation)")
                    }
                try await gate.wait()
                return BrowseFixtures.transferResult(
                    items,
                    to: destination,
                    renamedTo: [TestFile.aText: TestFile.spacedText]
                )
            }
        }

        await store.send(.duplicateSelectionButtonTapped)
        await store.receive(\.transfer.perform) {
            $0.isPerformingFileAction = true
            $0.transfer.phase = .running(BrowseFeature.TransferRetry(
                items: [original], destination: SampleName.documents, operation: .copy, shouldClearClipboard: false,
                resolution: .keepBoth
            ), progress: 0)
        }
        gate.open()
        await BrowseFixtures.receiveCopyIntoOpenFolder(
            store,
            listed: [BrowseFixtures.file(TestFile.spacedText, in: SampleName.documents)],
            message: L10n.Browse.transferCopied(1),
            clearsClipboard: false
        )
        #expect(requests.value == ["Documents/a.txt to Documents as copy"])
    }

    enum SlotHolder: CaseIterable, Sendable {
        case delete, extraction, create
    }

    @Test(
        "A delete, extraction or create that ends while a busy Duplicate runs frees the file action slot",
        arguments: SlotHolder.allCases
    )
    func aSlotHolderEndingDuringABusyDuplicateFreesTheSlot(holder: SlotHolder) async {
        let original = BrowseFixtures.file(TestFile.aText, in: SampleName.documents)
        var state = makeState()
        state.items = [original]
        state.selectedItemIDs = [original.id]
        state.isPerformingFileAction = true
        switch holder {
        case .delete: state.delete.inFlight = [.fileAction]
        case .extraction: state.archive.inFlight = [.fileAction]
        case .create: state.newItem.isCreating = true
        }
        let gate = AsyncGate()
        let store = BrowseFixtures.store(state) {
            $0.filesClient.transferItems = { _, items, destination, _, _ in
                try await gate.wait()
                return BrowseFixtures.transferResult(
                    items,
                    to: destination,
                    renamedTo: [TestFile.aText: TestFile.spacedText]
                )
            }
        }

        await store.send(.duplicateSelectionButtonTapped)
        await store.receive(\.transfer.perform) {
            $0.transfer.phase = .running(BrowseFeature.TransferRetry(
                items: [original], destination: SampleName.documents, operation: .copy, shouldClearClipboard: false,
                resolution: .keepBoth
            ), progress: 0)
        }
        await endSlotHolder(store, holder)
        #expect(!store.state.isPerformingFileAction)
        gate.open()
        await BrowseFixtures.receiveCopyIntoOpenFolder(
            store,
            listed: [BrowseFixtures.file(TestFile.spacedText, in: SampleName.documents)],
            message: L10n.Browse.transferCopied(1),
            clearsClipboard: false
        )
    }

    func endSlotHolder(_ store: TestStoreOf<BrowseFeature>, _ holder: SlotHolder) async {
        let error = FilesClientError.server(statusCode: 500)
        let message = switch holder {
        case .delete: error.message(titled: L10n.Error.deleteFailed)
        case .extraction: error.message(titled: L10n.Error.archiveFailed)
        case .create: error.userMessage
        }
        let shown: (inout BrowseFeature.State) -> Void = {
            $0.fileActionErrorMessage = message
            $0.toast.raise(.warning(message))
        }
        switch holder {
        case .delete:
            await store.send(.delete(.deleteResponse(.failure(error)))) {
                $0.delete.inFlight = []
                $0.isPerformingFileAction = false
            }
            await store.receive(\.delete.delegate.failed, assert: shown)
        case .extraction:
            await store.send(.archive(.extractResponse(.failure(error)))) {
                $0.archive.inFlight = []
                $0.isPerformingFileAction = false
            }
            await store.receive(\.archive.delegate.failed, assert: shown)
        case .create:
            await store.send(.newItem(.newFolderResponse(.failure(error)))) {
                $0.newItem.isCreating = false
                $0.isPerformingFileAction = false
            }
            await store.receive(\.newItem.delegate.failed, assert: shown)
        }
    }

    @Test("Duplicate does nothing at the root")
    func duplicateDoesNothingAtTheRoot() async {
        let volume = BrowseFixtures.folder(TestFolder.files)
        var state = makeState("")
        state.items = [volume]
        state.selectedItemIDs = [volume.id]
        let store = BrowseFixtures.store(state)

        await store.send(.duplicateSelectionButtonTapped)
    }

    @Test("Paste on a folder row checks that folder's listing for clashes, as the web's Paste on a folder does")
    func pasteIntoAFolderRowChecksThatFolder() async {
        let photos = BrowseFixtures.folder(SampleName.photos, in: SampleName.documents)
        let clash = BrowseFixtures.file(incoming.name, in: photos.id)
        let asked = LockIsolated<[String]>([])
        var state = makeState()
        state.items = [photos]
        state.$clipboard.withLock { $0 = FileClipboard(items: [incoming], operation: .copy) }
        #expect(state.canPaste(into: photos.id))
        let store = BrowseFixtures.store(state) {
            $0.filesClient.browse = { _, path in
                asked.withValue { $0.append(path) }
                return BrowseResult(items: [clash], access: BrowseTestSupport.fullAccess, path: path)
            }
        }
        let retry = BrowseFeature.TransferRetry(
            items: [incoming],
            destination: photos.id,
            operation: .copy,
            shouldClearClipboard: false
        )

        await store.send(.pasteIntoButtonTapped(
            BrowseFixtures.folder(TestFolder.elsewhere, in: TestFolder.inbox),
            keepItemsAfterCopy: true
        ))
        await store.send(.pasteIntoButtonTapped(photos, keepItemsAfterCopy: true))
        await store.receive(\.transfer.run) {
            $0.isPerformingFileAction = true
            $0.transfer.phase = .running(retry, progress: 0)
        }
        await store.receive(\.transfer.transferConflictCheckResponse.success) {
            $0.isPerformingFileAction = false
            $0.transfer.phase = .conflict(BrowseFeature.TransferConflict(retry: retry, collidingItems: [clash]))
        }
        #expect(asked.value == [photos.id])
    }
}
