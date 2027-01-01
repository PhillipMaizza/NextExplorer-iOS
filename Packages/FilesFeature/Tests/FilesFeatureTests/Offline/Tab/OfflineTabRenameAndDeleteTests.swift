import ComposableArchitecture
import FilesClient
@testable import FilesFeature
import FilesSettings
import Foundation
import Localization
import Testing
import TestUtils

/// Renaming and bulk deleting local downloads, plus how a refresh failure is shown.
@Suite(.isolatedDependencies)
@MainActor
struct OfflineTabRenameAndDeleteTests {
    private func download(_ name: String) -> LocalDownload {
        LocalDownload(
            url: URL(fileURLWithPath: "\(TestPath.tmpDownloads)\(name)"),
            fileName: name,
            size: 10,
            modifiedDate: MockDate.date
        )
    }

    private func state(downloads: [LocalDownload], renameItem: LocalDownload? = nil) -> OfflineTabFeature.State {
        var state = OfflineTabFeature.State()
        state.downloads = IdentifiedArray(uniqueElements: downloads)
        state.savedFile.renameItem = renameItem
        return state
    }

    // MARK: rename

    @Test
    func renameTappedOpensTheRenamePromptAndCancelClosesIt() async {
        let item = download(TestFile.oldPDF)
        let store = TestStore(initialState: state(downloads: [item])) { OfflineTabFeature() }

        await store.send(.savedFile(.renameButtonTapped(item))) { $0.savedFile.renameItem = item }
        await store.send(.savedFile(.renameCancelled)) { $0.savedFile.renameItem = nil }
    }

    @Test
    func confirmingARenameTrimsTheNameRenamesOnDiskAndReloadsTheAccountsList() async {
        let item = download(TestFile.oldPDF)
        let renamed = download(TestFile.newPDF)
        let renames = LockIsolated<[String]>([])
        let listedScopes = LockIsolated<[String]>([])
        let initial = state(downloads: [item], renameItem: item)
        initial.$downloadScope.withLock { $0 = TestAccountID.alice }
        let store = TestStore(initialState: initial) {
            OfflineTabFeature()
        } withDependencies: {
            $0.localDownloadStore.rename = { url, name in
                renames.withValue { $0.append("\(url.lastPathComponent)>\(name)") }
                return renamed.url
            }
            $0.localDownloadStore.list = { scope in
                listedScopes.withValue { $0.append(scope) }
                return [renamed]
            }
        }

        await store.send(.savedFile(.renameConfirmed("  \(TestFile.newPDF)\n")))
        await store.receive(\.savedFile.renameResponse.success) { $0.savedFile.renameItem = nil }
        await store.receive(\.savedFile.delegate.renamed) { $0.downloads = [renamed] }

        #expect(renames.value == ["\(TestFile.oldPDF)>\(TestFile.newPDF)"])
        #expect(listedScopes.value == [TestAccountID.alice])
    }

    @Test(arguments: ["", "   \n", TestFile.oldPDF, "  \(TestFile.oldPDF) "])
    func aBlankOrUnchangedNameJustClosesThePromptWithoutTouchingTheDisk(_ name: String) async {
        let item = download(TestFile.oldPDF)
        let store = TestStore(initialState: state(downloads: [item], renameItem: item)) { OfflineTabFeature() }

        await store.send(.savedFile(.renameConfirmed(name))) { $0.savedFile.renameItem = nil }
    }

    @Test
    func confirmingWithNoRenameTargetDoesNothing() async {
        let store = TestStore(initialState: state(downloads: [download(TestFile.oldPDF)])) { OfflineTabFeature() }

        await store.send(.savedFile(.renameConfirmed(TestFile.newPDF)))
    }

    struct FailureCase: Sendable {
        let error: any Error
        let expected: FilesClientError
    }

    nonisolated static let renameFailures = [
        FailureCase(
            error: CocoaError(.fileWriteFileExists),
            expected: .serverMessage(statusCode: 0, message: L10n.Browse.transferConflictMessageOne(TestFile.newPDF))
        ),
        FailureCase(
            error: CocoaError(.fileWriteInvalidFileName),
            expected: .serverMessage(statusCode: 0, message: L10n.Browse.nameErrorSeparators)
        ),
        FailureCase(
            error: CocoaError(.fileNoSuchFile),
            expected: .serverMessage(statusCode: 404, message: L10n.Downloads.errorMissing)
        ),
        FailureCase(
            error: CocoaError(.fileReadNoSuchFile),
            expected: .serverMessage(statusCode: 404, message: L10n.Downloads.errorMissing)
        ),
        FailureCase(
            error: CocoaError(.fileWriteOutOfSpace),
            expected: .serverMessage(statusCode: 0, message: L10n.Downloads.errorGeneric)
        ),
        FailureCase(
            error: URLError(.badURL),
            expected: .serverMessage(statusCode: 0, message: L10n.Downloads.errorGeneric)
        ),
        FailureCase(error: FilesClientError.offline, expected: .offline),
    ]

    @Test(arguments: renameFailures)
    func aFailedRenameSaysWhyInThePromptAndOnlyAMissingFileClosesIt(_ testCase: FailureCase) async {
        let item = download(TestFile.oldPDF)
        let error = testCase.error
        let store = TestStore(initialState: state(downloads: [item], renameItem: item)) {
            OfflineTabFeature()
        } withDependencies: {
            $0.localDownloadStore.rename = { _, _ in throw error }
        }

        await store.send(.savedFile(.renameConfirmed(TestFile.newPDF)))
        let message = testCase.expected.userMessage
        if message == L10n.Downloads.errorMissing {
            await store.receive(\.savedFile.renameResponse.failure) { $0.savedFile.renameItem = nil }
            await store.receive(\.savedFile.delegate.failed) { $0.actionErrorMessage = message }
        } else {
            await store.receive(\.savedFile.renameResponse.failure) { $0.savedFile.renameError = message }
        }

        #expect(store.state.downloads == [item])
    }

    // MARK: bulk delete

    @Test
    func bulkDeleteNeedsASelectionBeforeItAsksForConfirmation() async {
        let store = TestStore(initialState: state(downloads: [download(TestFile.oldPDF)])) { OfflineTabFeature() }

        await store.send(.bulkDeleteButtonTapped)
    }

    @Test
    func bulkDeleteAsksForConfirmationAndCancelDismissesItKeepingTheSelection() async {
        let item = download(TestFile.oldPDF)
        var initial = state(downloads: [item])
        initial.selectedDownloadIDs = [item.id]
        let store = TestStore(initialState: initial) { OfflineTabFeature() }

        await store.send(.bulkDeleteButtonTapped) { $0.bulkDeletePhase = .confirming }
        await store.send(.bulkDeleteCancelled) { $0.bulkDeletePhase = .idle }

        #expect(store.state.selectedDownloadIDs == [item.id])
    }

    @Test
    func deletingTheTableSelectionReplacesAnEarlierSelectionAndAsksForConfirmation() async {
        let earlier = download(TestFile.oldPDF)
        let first = download(TestFile.newPDF)
        let second = download(TestFile.thirdPDF)
        var initial = state(downloads: [earlier, first, second])
        initial.selectedDownloadIDs = [earlier.id]
        let store = TestStore(initialState: initial) { OfflineTabFeature() }

        await store.send(.deleteSelectionButtonTapped([first.id, second.id])) {
            $0.selectedDownloadIDs = [first.id, second.id]
            $0.bulkDeletePhase = .confirming
        }
    }

    @Test
    func deletingAnEmptyTableSelectionClearsTheSelectionWithoutAsking() async {
        let earlier = download(TestFile.oldPDF)
        var initial = state(downloads: [earlier])
        initial.selectedDownloadIDs = [earlier.id]
        let store = TestStore(initialState: initial) { OfflineTabFeature() }

        await store.send(.deleteSelectionButtonTapped([])) { $0.selectedDownloadIDs = [] }
    }

    @Test
    func confirmedBulkDeleteRemovesOnlyTheFilesThatWereActuallyDeletedAndKeepsTheOthersSelected() async {
        let first = download(TestFile.oldPDF)
        let stuck = download("locked.pdf")
        let last = download(TestFile.newPDF)
        var initial = state(downloads: [first, stuck, last])
        initial.isSelecting = true
        initial.selectedDownloadIDs = [first.id, stuck.id, last.id]
        initial.bulkDeletePhase = .confirming
        let deleted = LockIsolated<[URL]>([])
        let store = TestStore(initialState: initial) {
            OfflineTabFeature()
        } withDependencies: {
            $0.localDownloadStore.delete = { url in
                deleted.withValue { $0.append(url) }
                if url == stuck.url {
                    throw CocoaError(.fileWriteNoPermission)
                }
            }
        }

        await store.send(.bulkDeleteConfirmed) { $0.bulkDeletePhase = .idle }
        await store.receive(\.bulkDeleteResponse) {
            $0.downloads = [stuck]
            $0.selectedDownloadIDs = [stuck.id]
        }

        #expect(deleted.value == [first.url, stuck.url, last.url])
    }

    @Test
    func confirmingBulkDeleteWithNothingSelectedOnlyDismissesTheDialog() async {
        var initial = state(downloads: [download(TestFile.oldPDF)])
        initial.bulkDeletePhase = .confirming
        let store = TestStore(initialState: initial) { OfflineTabFeature() }

        await store.send(.bulkDeleteConfirmed) { $0.bulkDeletePhase = .idle }
    }

    // MARK: refresh failures

    @Test
    func aFailedRefreshOfAnEmptyListIsAFullScreenError() async {
        let store = TestStore(initialState: state(downloads: [])) { OfflineTabFeature() }

        await store
            .send(.downloadsResponse(.failure(.offline))) { $0.phase = .failed(FilesClientError.offline.userMessage) }
    }

    @Test
    func aFailedRefreshOverAPopulatedListKeepsTheListAndToasts() async {
        let item = download(TestFile.oldPDF)
        let store = TestStore(initialState: state(downloads: [item])) { OfflineTabFeature() }

        await store.send(.downloadsResponse(.failure(.offline))) {
            $0.phase = .loaded
            $0.actionErrorMessage = FilesClientError.offline.message(titled: L10n.Error.refreshFailed)
        }

        #expect(store.state.downloads == [item])
    }
}
