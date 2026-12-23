import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

/// The selection driven actions behind the Mac file table's keyboard and Edit menu commands. They
/// stage, delete, rename and inspect whatever rows the table has selected, without select mode.
@Suite(.isolatedDependencies)
@MainActor
struct BrowseKeyboardActionsTests {
    private let first = BrowseFixtures.file(TestFile.aText, in: TestFolder.docs)
    private let second = BrowseFixtures.file(TestFile.bText, in: TestFolder.docs)
    private let third = BrowseFixtures.file(TestFile.cText, in: TestFolder.docs)

    private func access(canWrite: Bool = true, canDelete: Bool = true) -> FileAccess {
        FileAccess(
            canRead: true,
            canWrite: canWrite,
            canUpload: true,
            canDelete: canDelete,
            canShare: false,
            canDownload: true
        )
    }

    private func makeStore(
        items: [FileItem],
        selected: [FileItem],
        access: FileAccess? = nil,
        isSelecting: Bool = false,
        configure: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<BrowseFeature> {
        var state = BrowseFixtures.state(
            TestFolder.docs,
            title: TestFolder.docs,
            items: items,
            access: access ?? self.access()
        )
        state.selectedItemIDs = Set(selected.map(\.id))
        state.isSelecting = isSelecting
        return BrowseFixtures.store(state, configure: configure)
    }

    // MARK: Selection

    // MARK: Clipboard

    @Test("Copy stages every selected item in listing order")
    func copySelectionStagesEverySelectedItemInListOrder() async {
        let store = makeStore(items: [first, second, third], selected: [third, first])

        await store.send(.copySelectionButtonTapped) {
            $0.$clipboard.withLock { $0 = FileClipboard(items: [first, third], operation: .copy) }
            $0.clipboardStagedMessage = L10n.Browse.clipboardCopiedMany(2)
            #if os(iOS)
                $0.toast.raise(.clipboardStaged(L10n.Browse.clipboardCopiedMany(2), isInPreview: false))
            #endif
        }
    }

    @Test("Cut stages the selection as a move")
    func cutSelectionStagesAMove() async {
        let store = makeStore(items: [first], selected: [first])

        await store.send(.cutSelectionButtonTapped) {
            $0.$clipboard.withLock { $0 = FileClipboard(items: [first], operation: .move) }
            $0.clipboardStagedMessage = L10n.Browse.clipboardCutOne(TestFile.aText)
            #if os(iOS)
                $0.toast.raise(.clipboardStaged(L10n.Browse.clipboardCutOne(TestFile.aText), isInPreview: false))
            #endif
        }
    }

    @Test("Copy and Cut from the keyboard leave select mode", arguments: [
        (
            BrowseFeature.Action.copySelectionButtonTapped,
            TransferOperation.copy,
            L10n.Browse.clipboardCopiedOne(TestFile.aText)
        ),
        (.cutSelectionButtonTapped, .move, L10n.Browse.clipboardCutOne(TestFile.aText)),
    ])
    func stagingInSelectModeLeavesIt(
        action: BrowseFeature.Action,
        operation: TransferOperation,
        message: String
    ) async {
        let store = makeStore(items: [first], selected: [first], isSelecting: true)

        await store.send(action) {
            $0.$clipboard.withLock { $0 = FileClipboard(items: [first], operation: operation) }
            $0.clipboardStagedMessage = message
            #if os(iOS)
                $0.toast.raise(.clipboardStaged(message, isInPreview: false))
            #endif
            $0.isSelecting = false
            $0.selectedItemIDs = []
        }
    }

    @Test("Cut and Delete are ignored without the right to delete", arguments: [
        BrowseFeature.Action.cutSelectionButtonTapped, .deleteSelectionButtonTapped,
    ])
    func cutAndDeleteAreIgnoredWithoutDeletePermission(action: BrowseFeature.Action) async {
        let store = makeStore(items: [first], selected: [first], access: access(canDelete: false))

        await store.send(action)
    }

    // MARK: Delete and rename

    @Test("Deleting one selected item asks to delete that item, checking its shares")
    func deleteSelectionOfOneItemRoutesToTheSingleDelete() async {
        let store = makeStore(items: [first], selected: [first]) {
            $0.filesClient.deleteImpact = { _, _ in DeleteImpact(shareCount: 0) }
        }

        await store.send(.deleteSelectionButtonTapped)
        await store.receive(.deleteButtonTapped(first))
        await store.receive(\.delete.deleteRequested) {
            $0.delete.phase = .confirming(.item(first), .checking)
        }
        await store.receive(\.delete.deleteImpactResponse.success) {
            $0.delete.phase = .confirming(.item(first), .loaded(DeleteImpact(shareCount: 0)))
        }
    }

    @Test("Deleting several selected items asks to delete them together, checking their shares")
    func deleteSelectionOfSeveralItemsRoutesToTheBulkDelete() async {
        let store = makeStore(items: [first, second], selected: [first, second]) {
            $0.filesClient.deleteImpact = { _, _ in DeleteImpact(shareCount: 0) }
        }

        await store.send(.deleteSelectionButtonTapped)
        await store.receive(.bulkDeleteButtonTapped)
        await store.receive(\.delete.deleteRequested) {
            $0.delete.phase = .confirming(.selection([first, second]), .checking)
        }
        await store.receive(\.delete.deleteImpactResponse.success) {
            $0.delete.phase = .confirming(.selection([first, second]), .loaded(DeleteImpact(shareCount: 0)))
        }
    }

    @Test("Rename needs exactly one selected item and the right to write")
    func renameSelectionNeedsExactlyOneItemAndWriteAccess() async {
        let several = makeStore(items: [first, second], selected: [first, second])
        await several.send(.renameSelectionButtonTapped)

        let readOnly = makeStore(items: [first], selected: [first], access: access(canWrite: false))
        await readOnly.send(.renameSelectionButtonTapped)

        let single = makeStore(items: [first], selected: [first])
        await single.send(.renameSelectionButtonTapped)
        await single.receive(.renameButtonTapped(first)) {
            $0.renameSheetItem = first
        }
    }

    // MARK: Inspector

    @Test("Get Info on the item already shown closes the inspector")
    func getInfoOnTheItemAlreadyShownClosesTheInspector() async {
        var state = BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs, items: [first], access: access())
        state.selectedItemIDs = [first.id]
        state.inspector.infoItem = first
        let store = BrowseFixtures.store(state)

        await store.send(.infoSelectionButtonTapped)
        await store.receive(\.inspector.infoDismissed) {
            $0.inspector.infoItem = nil
        }
    }

    @Test("Get Info with nothing selected shows this folder, and again closes it")
    func getInfoWithNothingSelectedShowsTheFolder() async throws {
        let usageGate = AsyncGate()
        let store = makeStore(items: [first], selected: []) {
            $0.date = .constant(MockDate.date)
            $0.filesClient.fetchMetadata = { _, _ in throw FilesClientError.offline }
            $0.filesClient.fetchUsage = { _, _ in
                try await usageGate.wait()
                throw FilesClientError.offline
            }
        }
        let folder = try #require(store.state.folderItem(now: MockDate.date))
        #expect(folder.id == TestFolder.docs)
        #expect(folder.isDirectory)

        await store.send(.infoSelectionButtonTapped)
        await store.receive(\.inspector.infoButtonTapped) {
            $0.inspector.infoItem = folder
            $0.inspector.infoPhase = .loading
        }
        await store.receive(\.inspector.delegate.tapped)
        await store.receive(\.inspector.infoMetadataResponse.failure) {
            $0.inspector.infoPhase = .failed(L10n.Error.offline)
        }
        usageGate.open()
        await store.receive(\.inspector.infoUsageResponse.failure)

        await store.send(.infoSelectionButtonTapped)
        await store.receive(\.inspector.infoDismissed) {
            $0.inspector.infoItem = nil
            $0.inspector.infoPhase = .idle
        }
    }
}
