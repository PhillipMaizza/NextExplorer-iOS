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
    enum SlotRestart: CaseIterable, Sendable {
        case duplicate, delete, keptDelete, extraction, create
    }

    var duplicateRetry: BrowseFeature.TransferRetry {
        BrowseFeature.TransferRetry(
            items: [landed], destination: SampleName.documents, operation: .copy, shouldClearClipboard: false,
            resolution: .keepBoth
        )
    }

    @Test(
        "A file action that starts again over its own running work takes the freed slot again",
        arguments: SlotRestart.allCases
    )
    func aRestartOverItsOwnWorkTakesTheFreedSlot(restart: SlotRestart) async {
        var state = makeState()
        state.items = [landed]
        state.selectedItemIDs = [landed.id]
        switch restart {
        case .duplicate: state.transfer.phase = .running(duplicateRetry, progress: 0.5)
        case .delete: state.delete.phase = .confirming(.item(landed), .idle)
        case .keptDelete: state.delete.keptDeletes = [BrowseFeature.KeptDelete(
                item: landed, reason: nil, size: nil, budgetBytes: nil
            )]
        case .extraction: break
        case .create: state.newItem.isCreating = true
        }
        if restart == .delete || restart == .keptDelete {
            state.delete.inFlight = [.fileAction]
        } else if restart == .extraction {
            state.archive.inFlight = [.fileAction]
        }
        let error = FilesClientError.server(statusCode: 500)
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
            $0.filesClient.deleteItems = { _, _, _, _ in throw error }
            $0.filesClient.extractArchiveEntries = { _, _, _ in throw error }
            $0.filesClient.createFolder = { _, _, _ in throw error }
        }
        await startAgain(store, restart)
        #expect(store.state.isPerformingFileAction)
        gate.open()
        await endRestart(store, restart, error: error)
        #expect(!store.state.isPerformingFileAction)
    }

    func startAgain(_ store: TestStoreOf<BrowseFeature>, _ restart: SlotRestart) async {
        switch restart {
        case .duplicate:
            await store.send(.duplicateSelectionButtonTapped)
            await store.receive(\.transfer.perform) {
                $0.isPerformingFileAction = true
                $0.transfer.phase = .running(self.duplicateRetry, progress: 0)
            }
        case .delete:
            await store.send(.delete(.deleteConfirmed(permanent: false))) {
                $0.delete.deletingIDs = [landed.id]
                $0.delete.phase = .idle
                $0.isPerformingFileAction = true
            }
        case .keptDelete:
            await store.send(.delete(.keptDeletePermanentlyConfirmed(screenWork: []))) {
                $0.delete.keptDeletes = []
                $0.isPerformingFileAction = true
            }
        case .extraction:
            await store.send(.archive(.extractRequested(.entries(landed, [TestFile.aText]), screenWork: []))) {
                $0.archive.fileActionProgressMessage = L10n.Browse.progressExtracting
                $0.isPerformingFileAction = true
            }
        case .create:
            await store.send(.newFolderConfirmed(TestFolder.inbox))
            await store.receive(\.newItem.createFolder) {
                $0.isPerformingFileAction = true
            }
        }
    }

    func endRestart(_ store: TestStoreOf<BrowseFeature>, _ restart: SlotRestart, error: FilesClientError) async {
        let message = switch restart {
        case .delete, .keptDelete: error.message(titled: L10n.Error.deleteFailed)
        case .extraction: error.message(titled: L10n.Error.archiveFailed)
        case .create, .duplicate: error.userMessage
        }
        let shown: (inout BrowseFeature.State) -> Void = {
            $0.fileActionErrorMessage = message
            $0.toast.raise(.warning(message))
        }
        switch restart {
        case .duplicate:
            await BrowseFixtures.receiveCopyIntoOpenFolder(
                store,
                listed: [BrowseFixtures.file(TestFile.spacedText, in: SampleName.documents)],
                message: L10n.Browse.transferCopiedTo(1, SampleName.documents),
                clearsClipboard: false
            )
        case .delete, .keptDelete:
            await store.receive(\.delete.deleteResponse) {
                $0.delete.deletingIDs = []
                $0.delete.inFlight = []
                $0.isPerformingFileAction = false
            }
            await store.receive(\.delete.delegate.failed, assert: shown)
        case .extraction:
            await store.receive(\.archive.extractResponse.failure) {
                $0.archive.inFlight = []
                $0.archive.fileActionProgressMessage = nil
                $0.isPerformingFileAction = false
            }
            await store.receive(\.archive.delegate.failed, assert: shown)
        case .create:
            await store.receive(\.newItem.newFolderResponse.failure) {
                $0.newItem.isCreating = false
                $0.isPerformingFileAction = false
            }
            await store.receive(\.newItem.delegate.failed, assert: shown)
        }
    }

    @Test("A delete confirmed with no open confirmation leaves a freed slot free while a delete runs")
    func aRefusedDeleteConfirmLeavesTheFreedSlotFree() async {
        var state = makeState()
        state.delete.inFlight = [.fileAction]
        let store = BrowseFixtures.store(state)

        await store.send(.delete(.deleteConfirmed(permanent: false)))
        #expect(!store.state.isPerformingFileAction)
    }

    enum DuplicateBystander: CaseIterable, Sendable {
        case delete, create
    }

    @Test(
        "A Duplicate that ends while a delete or create runs frees the file action slot",
        arguments: DuplicateBystander.allCases
    )
    func aDuplicateEndingDuringOtherWorkFreesTheSlot(bystander: DuplicateBystander) async {
        var state = makeState()
        state.items = [landed]
        state.selectedItemIDs = [landed.id]
        state.isPerformingFileAction = true
        switch bystander {
        case .delete: state.delete.inFlight = [.fileAction]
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
            $0.transfer.phase = .running(self.duplicateRetry, progress: 0)
        }
        gate.open()
        await BrowseFixtures.receiveCopyIntoOpenFolder(
            store,
            listed: [BrowseFixtures.file(TestFile.spacedText, in: SampleName.documents)],
            message: L10n.Browse.transferCopiedTo(1, SampleName.documents),
            clearsClipboard: false
        )
    }
}
