import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
@testable import FilesSettings
import FilesSupport
import FilesSupportTestSupport
import Foundation
import Localization
import ShareUploads
import Testing
import TestUtils

/// The reducer side of a drop on a folder row or the folder background. A move's answer writes the
/// shared undo stack, so the fake holds it until the test has asserted the send that started the move.
@Suite(.isolatedDependencies)
@MainActor
struct BrowseDropReducerTests {
    private let archive = BrowseDropFixtures.entry(TestFolder.archive, isFolder: true)

    private func state(items: [FileItem], access: FileAccess = BrowseFixtures.writableAccess) -> BrowseFeature.State {
        BrowseFixtures.loadedState(TestFolder.docs, items: items, access: access)
    }

    private func access(canWrite: Bool = true, canUpload: Bool = true, canDelete: Bool = true) -> FileAccess {
        FileAccess(
            canRead: true,
            canWrite: canWrite,
            canUpload: canUpload,
            canDelete: canDelete,
            canShare: false,
            canDownload: true
        )
    }

    private func stagedFile(_ name: String) -> PickedFile {
        PickedFile(id: UUID(0), fileURL: URL(fileURLWithPath: "/tmp/\(name)"), fileName: name, size: 10)
    }

    private nonisolated func staging(_ files: [PickedFile]) -> UploadStagingClient {
        UploadStagingClient(
            stageDocuments: { _ in
                AsyncStream { continuation in
                    for file in files {
                        continuation.yield(file)
                    }
                    continuation.finish()
                }
            },
            stagePhotos: { _ in AsyncStream { $0.finish() } },
            stageCameraCapture: { _ in nil },
            discard: { _ in },
            sweepStale: {}
        )
    }

    private func movingRetry(_ items: [FileItem], to destination: String) -> BrowseFeature.TransferRetry {
        BrowseFeature.TransferRetry(
            items: items,
            destination: destination,
            operation: .move,
            shouldClearClipboard: false
        )
    }

    /// A move into another folder checks that folder for name clashes, then transfers, and records
    /// where each row came from so undo can move it back.
    private func receiveMoveIntoArchive(
        _ store: TestStoreOf<BrowseFeature>, moved: [FileItem], remaining: [FileItem], gate: AsyncGate
    ) async {
        await store.receive(\.transfer.transferConflictCheckResponse) {
            $0.transfer.phase = $0.transfer.phase.keepingBoth
        }
        gate.open()
        await store.receive(\.transfer.transferResponse.success) {
            $0.isPerformingFileAction = false
            $0.transfer.phase = .idle
            $0.$undoStack.withLock {
                $0.record(FileUndoEntry(.moved(moved.map {
                    FileUndoEntry.MovedItem(
                        item: BrowseDropFixtures.entry($0.name, in: TestPath.docsArchive),
                        originalParent: TestFolder.docs
                    )
                })))
            }
        }
        await store.receive(\.transfer.delegate.transferred) {
            $0.transfer.transferSuccessMessage = L10n.Browse.transferMovedTo(moved.count, TestFolder.archive)
            $0.toast.raise(.transferred(L10n.Browse.transferMovedTo(moved.count, TestFolder.archive), canUndo: true))
            $0.items = IdentifiedArray(uniqueElements: remaining)
        }
        await store.receive(.delegate(.directoryContentsChanged))
        await store.receive(.delegate(.contentsChanged(.everything)))
    }

    @Test(
        "Dropping rows on a folder moves them all there in one request",
        arguments: [[SampleName.reportPDF], [TestFile.aPDF, TestFile.bPDF]]
    )
    func droppingRowsOnAFolderMovesThemThere(names: [String]) async {
        let rows = names.map { BrowseDropFixtures.entry($0) }
        let gate = AsyncGate()
        let requests = LockIsolated<[String]>([])
        let store = BrowseFixtures.store(state(items: rows + [archive])) {
            $0.filesClient.browse = { _, path in BrowseResult(
                items: [],
                access: BrowseFixtures.writableAccess,
                path: path
            ) }
            $0.filesClient.transferItems = { _, items, destination, operation, _ in
                requests.withValue { $0.append("\(operation) \(items.map(\.id)) to \(destination)") }
                try await gate.wait()
                return BrowseFixtures.transferResult(items, to: destination)
            }
        }

        await store.send(.itemsDroppedOnFolder(ids: rows.map(\.id), folder: archive))
        await store.receive(\.transfer.run) {
            $0.isPerformingFileAction = true
            $0.transfer.phase = .running(movingRetry(rows, to: TestPath.docsArchive), progress: 0)
        }
        await receiveMoveIntoArchive(store, moved: rows, remaining: [archive], gate: gate)
        #expect(requests.value == ["move \(rows.map(\.id)) to Docs/Archive"])
    }

    @Test("Dropping a folder on itself moves nothing")
    func droppingAFolderOnItselfMovesNothing() async {
        // No filesClient override: a transfer fails the test as unimplemented.
        let store = BrowseFixtures.store(state(items: [archive]))

        await store.send(.itemsDroppedOnFolder(ids: [archive.id], folder: archive))
    }

    @Test("Dropping a folder on its own descendant moves nothing")
    func droppingAFolderOnItsOwnDescendantMovesNothing() async {
        let nested = BrowseDropFixtures.entry(TestFolder.year2024, in: TestPath.docsArchive, isFolder: true)
        let store = BrowseFixtures.store(state(items: [archive]))

        await store.send(.itemsDroppedOnFolder(ids: [archive.id], folder: nested))
    }

    @Test("Dropping rows from the same folder on the background moves nothing")
    func droppingRowsFromTheSameFolderOnTheBackgroundMovesNothing() async {
        let report = BrowseDropFixtures.entry(SampleName.reportPDF)
        let store = BrowseFixtures.store(state(items: [report]))

        await store.send(.itemsDroppedFromOtherWindow([report], destination: TestFolder.docs))
    }

    @Test("Moving rows onto a folder needs the right to delete from this one")
    func droppingOnAFolderNeedsDeleteAccess() async {
        let report = BrowseDropFixtures.entry(SampleName.reportPDF)
        let store = BrowseFixtures.store(state(items: [report, archive], access: access(canDelete: false)))

        await store.send(.itemsDroppedOnFolder(ids: [report.id], folder: archive))
    }

    @Test("Moving in rows from another window needs the right to create files here")
    func droppingFromAnotherWindowNeedsCreateAccess() async {
        let store = BrowseFixtures.store(state(items: [], access: access(canUpload: false)))

        await store.send(.itemsDroppedFromOtherWindow(
            [BrowseDropFixtures.entry(TestFile.zPDF, in: TestValue.other)],
            destination: TestFolder.docs
        ))
    }

    @Test("A name clash on the drop raises the transfer conflict prompt")
    func aNameClashOnTheDropRaisesTheTransferConflictPrompt() async {
        let report = BrowseDropFixtures.entry(SampleName.reportPDF)
        let clash = BrowseDropFixtures.entry(SampleName.reportPDF, in: TestPath.docsArchive)
        let store = BrowseFixtures.store(state(items: [report, archive])) {
            $0.filesClient.browse = { _, path in BrowseResult(
                items: [clash],
                access: BrowseFixtures.writableAccess,
                path: path
            ) }
        }

        await store.send(.itemsDroppedOnFolder(ids: [report.id], folder: archive))
        await store.receive(\.transfer.run) {
            $0.isPerformingFileAction = true
            $0.transfer.phase = .running(movingRetry([report], to: TestPath.docsArchive), progress: 0)
        }
        await store.receive(\.transfer.transferConflictCheckResponse) {
            $0.isPerformingFileAction = false
            $0.transfer.phase = .conflict(BrowseFeature.TransferConflict(
                retry: movingRetry([report], to: TestPath.docsArchive),
                collidingItems: [clash]
            ))
        }
    }

    @Test("Cancel while the drop still checks the destination ends the run and reads the folder again")
    func cancelDuringTheConflictCheckEndsTheRunAndReloads() async {
        let report = BrowseDropFixtures.entry(SampleName.reportPDF)
        let favorites = AsyncGate()
        let listings = LockIsolated(0)
        let store = BrowseFixtures.store(state(items: [report, archive])) {
            $0.serveEmptyFolders()
            $0.holdFavorites(favorites)
            $0.filesClient.browse = { _, path in
                // The first listing is the destination check, left hanging for Cancel to stop.
                if listings.withValue({ $0 += 1; return $0 }) == 1 {
                    try await suspendUntilCancelled()
                }
                return BrowseResult(items: [], access: BrowseTestSupport.readOnlyAccess, path: path)
            }
        }

        await store.send(.itemsDroppedOnFolder(ids: [report.id], folder: archive))
        await store.receive(\.transfer.run) {
            $0.isPerformingFileAction = true
            $0.transfer.phase = .running(movingRetry([report], to: TestPath.docsArchive), progress: 0)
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

    @Test("A rejected move shows the server's message and keeps the row")
    func aRejectedMoveSurfacesTheServerMessage() async {
        let report = BrowseDropFixtures.entry(SampleName.reportPDF)
        let rejection = FilesClientError.forbidden(message: "Read only folder")
        let store = BrowseFixtures.store(state(items: [report, archive])) {
            $0.filesClient.browse = { _, path in BrowseResult(
                items: [],
                access: BrowseFixtures.writableAccess,
                path: path
            ) }
            $0.filesClient.transferItems = { _, _, _, _, _ in throw rejection }
        }

        await store.send(.itemsDroppedOnFolder(ids: [report.id], folder: archive))
        await store.receive(\.transfer.run) {
            $0.isPerformingFileAction = true
            $0.transfer.phase = .running(movingRetry([report], to: TestPath.docsArchive), progress: 0)
        }
        await store.receive(\.transfer.transferConflictCheckResponse) {
            $0.transfer.phase = .running(
                movingRetry([report], to: TestPath.docsArchive).resolved(.keepBoth),
                progress: 0
            )
        }
        await store.receive(\.transfer.transferResponse.failure) {
            $0.isPerformingFileAction = false
            $0.transfer.phase = .failed(movingRetry([report], to: TestPath.docsArchive).resolved(.keepBoth))
            $0.transfer.transferErrorMessage = rejection.message(titled: L10n.Error.transferFailed)
            $0.toast.raise(.transferFailed(rejection.message(titled: L10n.Error.transferFailed)))
        }
        await store.receive(\.transfer.delegate.failed)
    }

    @Test("Dropped files upload into the target folder")
    func droppedFilesUploadIntoTheTargetFolder() async {
        let url = URL(fileURLWithPath: TestPath.tmpAPhoto)
        let store = BrowseFixtures.store(state(items: [archive])) {
            $0.uploadStaging = staging([stagedFile(TestFile.aPhoto)])
        }

        await store.send(.uploads(.filesDroppedOnFolder([url], folder: archive)))
        await store.receive(\.uploads.delegate.folderDropWanted)
        await store.receive(\.uploads.folderDropAllowed)
        await store.receive(\.uploads.directUploadStaged)
        await store.receive(\.uploads.delegate.uploadRequested)
        await store.receive(.delegate(.tab(.uploadRequested([
            PendingUpload(
                id: UUID(0),
                fileURL: URL(fileURLWithPath: TestPath.tmpAPhoto),
                fileName: TestFile.aPhoto,
                destination: TestPath.docsArchive,
                size: stagedFile(TestFile.aPhoto).size
            ),
        ]))))
    }

    @Test("Dropped files without upload rights are ignored and their staged copies deleted")
    func droppedFilesWithoutUploadRightsAreIgnoredAndTheirStagedCopiesDeleted() async throws {
        let staged = try BrowseDropFixtures.stagedCopy()
        defer { BrowseDropFixtures.removeStagedCopy(staged) }
        let store = BrowseFixtures.store(state(items: [archive], access: access(canUpload: false)))

        await store.send(.uploads(.filesDroppedOnFolder([staged], folder: archive)))
        await store.receive(\.uploads.delegate.folderDropWanted)
        await store.finish()

        #expect(!FileManager.default.fileExists(atPath: staged.path))
    }

    @Test("Dropped files on a file row are ignored")
    func droppedFilesOnAFileRowAreIgnored() async {
        let report = BrowseDropFixtures.entry(SampleName.reportPDF)
        let store = BrowseFixtures.store(state(items: [report]))

        await store.send(.uploads(.filesDroppedOnFolder([URL(fileURLWithPath: TestPath.tmpAPhoto)], folder: report)))
    }
}
