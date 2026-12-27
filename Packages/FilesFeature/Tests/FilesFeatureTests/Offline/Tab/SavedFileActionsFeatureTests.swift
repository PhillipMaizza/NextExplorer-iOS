import ComposableArchitecture
import FilesClient
@testable import FilesFeature
import FilesSettings
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SavedFileActionsFeatureTests {
    private func download(_ name: String = TestID.name()) -> LocalDownload {
        LocalDownload(
            url: URL(fileURLWithPath: "\(TestPath.tmpDownloads)\(name)"),
            fileName: name,
            size: 10,
            modifiedDate: MockDate.date
        )
    }

    private func state(
        confirming: LocalDownload? = nil,
        renaming: LocalDownload? = nil,
        previewed: LocalDownload? = nil
    ) -> SavedFileActionsFeature.State {
        SavedFileActionsFeature.State(
            deleteConfirmationItem: confirming,
            rename: renaming.map { SavedFileActionsFeature.State.Rename(item: $0) },
            previewedDownload: previewed,
            downloadScope: TestAccountID.alice
        )
    }

    struct FailureCase: Sendable {
        let error: any Error
        let expected: FilesClientError
    }

    nonisolated static let storeFailures = [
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

    // MARK: preview

    @Test
    func aPreviewOpensFromARow() async {
        let item = download()
        let store = TestStore(initialState: state()) { SavedFileActionsFeature() }

        await store.send(.downloadPreviewButtonTapped(item)) { $0.previewedDownload = item }
    }

    @Test
    func closingThePreviewClearsIt() async {
        let item = download()
        let store = TestStore(initialState: state(previewed: item)) { SavedFileActionsFeature() }

        await store.send(.previewDismissed) { $0.previewedDownload = nil }
    }

    @Test
    func theBindingsOfTheSheetsWriteTheirItems() async {
        let item = download()
        let store = TestStore(initialState: state(renaming: item, previewed: item)) { SavedFileActionsFeature() }

        await store.send(.binding(.set(\.renameItem, nil))) { $0.renameItem = nil }
        await store.send(.binding(.set(\.previewedDownload, nil))) { $0.previewedDownload = nil }
    }

    // MARK: delete

    @Test
    func deleteFromThePreviewClosesItAndAsksForConfirmation() async {
        let item = download()
        let store = TestStore(initialState: state(previewed: item)) { SavedFileActionsFeature() }

        await store.send(.deleteButtonTapped(item)) {
            $0.previewedDownload = nil
            $0.deleteConfirmationItem = item
        }
    }

    @Test
    func cancellingTheDeleteConfirmationDropsTheItem() async {
        let item = download()
        let store = TestStore(initialState: state(confirming: item)) { SavedFileActionsFeature() }

        await store.send(.deleteCancelled) { $0.deleteConfirmationItem = nil }
    }

    @Test
    func confirmingTheDeleteRemovesTheFileAndReportsItsID() async {
        let item = download()
        let deleted = LockIsolated<[URL]>([])
        let store = TestStore(initialState: state(confirming: item)) {
            SavedFileActionsFeature()
        } withDependencies: {
            $0.localDownloadStore.delete = { url in deleted.withValue { $0.append(url) } }
        }

        await store.send(.deleteConfirmed) { $0.deleteConfirmationItem = nil }
        await store.receive(.delegate(.removed(item.id)))

        #expect(deleted.value == [item.url])
    }

    @Test
    func confirmingTheDeleteWithNothingToDeleteDoesNothing() async {
        let store = TestStore(initialState: state()) { SavedFileActionsFeature() }

        await store.send(.deleteConfirmed)
    }

    @Test(arguments: storeFailures)
    func aFailedDeleteReportsTheSpecificReason(_ testCase: FailureCase) async {
        let item = download()
        let error = testCase.error
        let store = TestStore(initialState: state(confirming: item)) {
            SavedFileActionsFeature()
        } withDependencies: {
            $0.localDownloadStore.delete = { _ in throw error }
        }

        await store.send(.deleteConfirmed) { $0.deleteConfirmationItem = nil }
        await store.receive(.delegate(.failed(testCase.expected.message(titled: L10n.Error.deleteFailed))))
    }

    // MARK: rename

    @Test
    func renameFromThePreviewClosesItAndOpensThePrompt() async {
        let item = download()
        let store = TestStore(initialState: state(previewed: item)) { SavedFileActionsFeature() }

        await store.send(.renameButtonTapped(item)) {
            $0.previewedDownload = nil
            $0.renameItem = item
        }
    }

    @Test
    func cancellingTheRenameDropsTheItem() async {
        let item = download()
        let store = TestStore(initialState: state(renaming: item)) { SavedFileActionsFeature() }

        await store.send(.renameCancelled) { $0.renameItem = nil }
    }

    @Test
    func confirmingARenameTrimsTheNameRenamesOnDiskAndReloadsTheAccountsList() async {
        let item = download()
        let renamed = download()
        let renames = LockIsolated<[String]>([])
        let listedScopes = LockIsolated<[String]>([])
        let store = TestStore(initialState: state(renaming: item)) {
            SavedFileActionsFeature()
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

        await store.send(.renameConfirmed("  \(renamed.fileName)\n"))
        await store.receive(\.renameResponse.success) { $0.renameItem = nil }
        await store.receive(.delegate(.renamed([renamed])))

        #expect(renames.value == ["\(item.fileName)>\(renamed.fileName)"])
        #expect(listedScopes.value == [TestAccountID.alice])
    }

    @Test(arguments: ["", "   \n"])
    func aBlankNameJustClosesThePromptWithoutTouchingTheDisk(_ name: String) async {
        let store = TestStore(initialState: state(renaming: download())) { SavedFileActionsFeature() }

        await store.send(.renameConfirmed(name)) { $0.renameItem = nil }
    }

    @Test
    func anUnchangedNameJustClosesThePromptWithoutTouchingTheDisk() async {
        let item = download()
        let store = TestStore(initialState: state(renaming: item)) { SavedFileActionsFeature() }

        await store.send(.renameConfirmed("  \(item.fileName) ")) { $0.renameItem = nil }
    }

    @Test
    func aTakenNameIsNamedInThePrompt() async {
        let store = TestStore(initialState: state(renaming: download())) {
            SavedFileActionsFeature()
        } withDependencies: {
            $0.localDownloadStore.rename = { _, _ in throw CocoaError(.fileWriteFileExists) }
        }

        await store.send(.renameConfirmed(TestFile.newPDF))
        await store.receive(\.renameResponse.failure) {
            $0.renameError = L10n.Browse.transferConflictMessageOne(TestFile.newPDF)
        }
    }

    @Test
    func confirmingWithNoRenameTargetDoesNothing() async {
        let store = TestStore(initialState: state()) { SavedFileActionsFeature() }

        await store.send(.renameConfirmed(TestID.name()))
    }

    @Test(arguments: storeFailures)
    func aFailedRenameSaysWhyInThePromptAndOnlyAMissingFileClosesIt(_ testCase: FailureCase) async {
        let error = testCase.error
        let store = TestStore(initialState: state(renaming: download())) {
            SavedFileActionsFeature()
        } withDependencies: {
            $0.localDownloadStore.rename = { _, _ in throw error }
        }

        await store.send(.renameConfirmed(TestID.name()))
        let message = testCase.expected.userMessage
        guard message == L10n.Downloads.errorMissing else {
            await store.receive(\.renameResponse.failure) { $0.renameError = message }
            return
        }
        await store.receive(\.renameResponse.failure) { $0.renameItem = nil }
        await store.receive(.delegate(.failed(message)))
    }

    @Test
    func delegatesChangeNothingHere() async {
        let store = TestStore(initialState: state()) { SavedFileActionsFeature() }

        await store.send(.delegate(.removed(TestID.name())))
        await store.send(.delegate(.renamed([])))
        await store.send(.delegate(.failed(TestID.name())))
    }
}
