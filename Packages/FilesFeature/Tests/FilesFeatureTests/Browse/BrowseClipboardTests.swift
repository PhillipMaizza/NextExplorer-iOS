import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

/// Copy, paste and duplicate. A transfer answer writes the shared clipboard and undo stack, so the
/// fakes hold their answer until the test has asserted the send that started the transfer.
@Suite(.isolatedDependencies)
@MainActor
struct BrowseClipboardTests {
    let incoming = BrowseFixtures.file(TestFile.aText, in: TestFolder.inbox)
    let landed = BrowseFixtures.file(TestFile.aText, in: SampleName.documents)

    func makeState(
        _ path: String = SampleName.documents,
        access: FileAccess = BrowseFixtures.writableAccess
    ) -> BrowseFeature.State {
        BrowseFixtures.state(path, title: TestFolder.docs, access: access)
    }

    func pasteRetry(shouldClearClipboard: Bool) -> BrowseFeature.TransferRetry {
        BrowseFeature.TransferRetry(
            items: [incoming], destination: SampleName.documents, operation: .copy,
            shouldClearClipboard: shouldClearClipboard,
            resolution: .keepBoth
        )
    }

    // MARK: Staging

    @Test("Only a cut dims its rows: a move lists the staged paths, a copy lists none", arguments: [
        (TransferOperation.move, true),
        (.copy, false),
    ])
    func cutItemPathsFollowTheOperation(operation: TransferOperation, dims: Bool) {
        let clipboard = FileClipboard(items: [landed], operation: operation)
        #expect(clipboard.cutItemPaths == (dims ? [landed.id] : []))
    }

    @Test("The paste bar names what is staged and says whether it moves", arguments: [TransferOperation.move, .copy])
    func stagedClipboardNamesTheItem(operation: TransferOperation) {
        let state = makeState()
        #expect(state.stagedClipboard == nil)

        state.$clipboard.withLock { $0 = FileClipboard(items: [landed], operation: operation) }
        #expect(state.stagedClipboard?.title == landed.name)
        #expect(state.stagedClipboard?.operation == operation)
        #expect((state.stagedClipboard?.refusal == nil) == state.canPasteHere)

        state.$clipboard.withLock { $0 = FileClipboard(items: [landed, landed], operation: operation) }
        #expect(state.stagedClipboard?.title == L10n.Shared.itemCount(2))
    }

    @Test("Copy stages the item and confirms with a toast")
    func copyTappedStagesTheItemAndConfirmsWithAToast() async {
        let store = BrowseFixtures.store(makeState())

        await store.send(.copyButtonTapped(landed)) {
            $0.$clipboard.withLock { $0 = FileClipboard(items: [landed], operation: .copy) }
            $0.clipboardStagedMessage = L10n.Browse.clipboardReadyOne(TestFile.aText)
            #if os(iOS)
                $0.toast.raise(.clipboardStaged(L10n.Browse.clipboardReadyOne(TestFile.aText), isInPreview: false))
            #endif
        }
    }

    @Test("Bulk copy stages the selection in listing order with a count toast and leaves select mode")
    func bulkCopyStagesTheSelectionWithACountToastAndExitsSelectMode() async {
        let first = BrowseFixtures.file(TestFile.aText, in: SampleName.documents)
        let second = BrowseFixtures.file(TestFile.bText, in: SampleName.documents)
        var state = makeState()
        state.items = [first, second]
        state.isSelecting = true
        state.selectedItemIDs = [first.id, second.id]
        let store = BrowseFixtures.store(state)

        await store.send(.bulkCopyButtonTapped) {
            $0.$clipboard.withLock { $0 = FileClipboard(items: [first, second], operation: .copy) }
            $0.clipboardStagedMessage = L10n.Browse.clipboardReadyMany(2)
            #if os(iOS)
                $0.toast.raise(.clipboardStaged(L10n.Browse.clipboardReadyMany(2), isInPreview: false))
            #endif
            $0.isSelecting = false
            $0.selectedItemIDs = []
        }
    }

    @Test("Bulk copy of a single selected item names it instead of counting it")
    func bulkCopyOfOneItemNamesIt() async {
        let only = BrowseFixtures.file(TestFile.aText, in: SampleName.documents)
        var state = makeState()
        state.items = [only, BrowseFixtures.file(TestFile.bText, in: SampleName.documents)]
        state.isSelecting = true
        state.selectedItemIDs = [only.id]
        let store = BrowseFixtures.store(state)

        await store.send(.bulkCopyButtonTapped) {
            $0.$clipboard.withLock { $0 = FileClipboard(items: [only], operation: .copy) }
            $0.clipboardStagedMessage = L10n.Browse.clipboardReadyOne(only.name)
            #if os(iOS)
                $0.toast.raise(.clipboardStaged(L10n.Browse.clipboardReadyOne(only.name), isInPreview: false))
            #endif
            $0.isSelecting = false
            $0.selectedItemIDs = []
        }
    }

    // MARK: Paste

    @Test("Paste copies into the current folder, lists the copy, and empties the clipboard when keep is off")
    func pasteCopiesIntoTheCurrentFolderAndClearsTheClipboardWhenKeepIsOff() async {
        let state = makeState()
        state.$clipboard.withLock { $0 = FileClipboard(items: [incoming], operation: .copy) }
        let gate = AsyncGate()
        let requests = LockIsolated<[String]>([])
        let store = BrowseFixtures.store(state) {
            $0.filesClient.transferItems = { _, items, destination, operation, _ in
                requests
                    .withValue {
                        $0.append("\(items.map(\.id).joined(separator: ",")) to \(destination) as \(operation)")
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
        gate.open()
        await BrowseFixtures.receiveCopyIntoOpenFolder(
            store, listed: [landed], message: L10n.Browse.transferCopiedTo(1, SampleName.documents),
            clearsClipboard: true
        )
        #expect(requests.value == ["Inbox/a.txt to Documents as copy"])
    }

    @Test("A running paste reports its progress to the bar")
    func pasteReportsItsProgress() async {
        let state = makeState()
        state.$clipboard.withLock { $0 = FileClipboard(items: [incoming], operation: .copy) }
        let gate = AsyncGate()
        let store = BrowseFixtures.store(state) {
            $0.filesClient.transferItems = { _, items, destination, _, onProgress in
                onProgress?(0.5)
                try await gate.wait()
                return BrowseFixtures.transferResult(items, to: destination)
            }
        }

        await store.send(.pasteButtonTapped(keepItemsAfterCopy: false))
        await store.receive(\.transfer.run) {
            $0.isPerformingFileAction = true
            $0.transfer.phase = .running(pasteRetry(shouldClearClipboard: true), progress: 0)
        }
        await store.receive(\.transfer.transferProgressed) {
            $0.transfer.phase = .running(pasteRetry(shouldClearClipboard: true), progress: 0.5)
        }
        gate.open()
        await BrowseFixtures.receiveCopyIntoOpenFolder(
            store, listed: [landed], message: L10n.Browse.transferCopiedTo(1, SampleName.documents),
            clearsClipboard: true
        )
    }

    @Test("Cancel during a transfer ends the run and reads the folder again")
    func transferCancelEndsTheRunAndReloads() async {
        var state = makeState()
        state.isPerformingFileAction = true
        state.transfer.phase = .running(pasteRetry(shouldClearClipboard: false), progress: 0.3)
        let favorites = AsyncGate()
        let store = BrowseFixtures.store(state) {
            $0.serveEmptyFolders()
            $0.serveListing([])
            $0.holdFavorites(favorites)
        }

        await store.send(.transfer(.transferCancelButtonTapped)) {
            $0.isPerformingFileAction = false
            $0.transfer.phase = .idle
        }
        await store.receive(\.transfer.delegate.cancelled) {
            $0.phase = .loading
        }
        await store.receive(\.itemsResponse.success) {
            $0.phase = .loaded
            $0.access = BrowseTestSupport.readOnlyAccess
            $0.items = []
        }
        await store.receive(\.offline.availabilityRequested)
        await store.receive(.delegate(.listingAnswered(.ok)))
        favorites.open()
        await store.receive(\.favoritesResponse) {
            $0.hasLoadedFavorites = true
        }
        await store.finish()
    }

    @Test("Cancel with no transfer running does nothing")
    func transferCancelWithNothingRunningDoesNothing() async {
        let store = BrowseFixtures.store(makeState())

        await store.send(.transfer(.transferCancelButtonTapped))
    }

    @Test("Paste keeps the clipboard when keep items after copy is on")
    func pasteKeepsTheClipboardWhenKeepItemsAfterCopyIsOn() async {
        let state = makeState()
        state.$clipboard.withLock { $0 = FileClipboard(items: [incoming], operation: .copy) }
        let gate = AsyncGate()
        let store = BrowseFixtures.store(state) {
            $0.filesClient.transferItems = { _, items, destination, _, _ in
                try await gate.wait()
                return BrowseFixtures.transferResult(items, to: destination)
            }
        }

        await store.send(.pasteButtonTapped(keepItemsAfterCopy: true))
        await store.receive(\.transfer.run) {
            $0.isPerformingFileAction = true
            $0.transfer.phase = .running(pasteRetry(shouldClearClipboard: false), progress: 0)
        }
        gate.open()
        await BrowseFixtures.receiveCopyIntoOpenFolder(
            store, listed: [landed], message: L10n.Browse.transferCopiedTo(1, SampleName.documents),
            clearsClipboard: false
        )
    }

    @Test("The paste message reports how many copies the server skipped")
    func pasteSuccessMessageReportsSkippedCopies() async {
        let second = BrowseFixtures.file(TestFile.bText, in: TestFolder.inbox)
        let third = BrowseFixtures.file(TestFile.cText, in: TestFolder.inbox)
        let state = makeState()
        state.$clipboard.withLock { $0 = FileClipboard(items: [incoming, second, third], operation: .copy) }
        let gate = AsyncGate()
        let store = BrowseFixtures.store(state) {
            $0.filesClient.transferItems = { _, items, destination, _, _ in
                try await gate.wait()
                return BrowseFixtures.transferResult([items[0], items[1]], to: destination, skipping: [items[2]])
            }
        }

        await store.send(.pasteButtonTapped(keepItemsAfterCopy: false))
        await store.receive(\.transfer.run) {
            $0.isPerformingFileAction = true
            $0.transfer.phase = .running(BrowseFeature.TransferRetry(
                items: [incoming, second, third], destination: SampleName.documents, operation: .copy,
                shouldClearClipboard: true, resolution: .keepBoth
            ), progress: 0)
        }
        gate.open()
        await BrowseFixtures.receiveCopyIntoOpenFolder(
            store,
            listed: [landed, BrowseFixtures.file(TestFile.bText, in: SampleName.documents)],
            message: L10n.Browse.transferCopiedWithSkipped(2, 1),
            clearsClipboard: true
        )
    }

    @Test("A failed paste keeps the clipboard and shows the server's message")
    func pasteFailureKeepsTheClipboardAndSurfacesAReadableError() async {
        let state = makeState()
        state.$clipboard.withLock { $0 = FileClipboard(items: [incoming], operation: .copy) }
        let store = BrowseFixtures.store(state) {
            $0.filesClient.transferItems = { _, _, _, _, _ in throw FilesClientError.serverMessage(
                statusCode: 500,
                message: TestFailure.nopeSentence
            ) }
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
    }

    // MARK: Duplicate
}
