import ComposableArchitecture
@testable import FilesSettings
import FilesSupport
import Foundation
import Testing
import TestUtils

extension UploadReviewFeatureTests {
    @Test
    func filesWithTheSameNameAreFlaggedTogether() {
        let first = file(TestFile.aPhoto, id: 0, size: 1)
        let twin = file(TestFile.aPhoto, id: 1, size: 2)
        let other = file(TestFile.bPhoto, id: 2, size: 3)

        #expect(state(files: [first, twin, other]).duplicateFileIDs == [first.id, twin.id])
        #expect(state(files: [first, other]).duplicateFileIDs.isEmpty)
    }

    @Test
    func renamingAFileGivesItTheTrimmedNameAndClearsTheDuplicateFlag() async {
        let first = file(TestFile.aPhoto, id: 0, size: 1)
        let twin = file(TestFile.aPhoto, id: 1, size: 2)
        let store = makeStore(state(files: [first, twin]))

        await store.send(.renameChanged(twin)) { $0.renamingFile = twin }
        await store.send(.renameConfirmed("  Copy.jpg \n")) {
            $0.files[id: twin.id] = PickedFile(id: twin.id, fileURL: twin.fileURL, fileName: "Copy.jpg", size: 2)
            $0.renamingFile = nil
        }
        #expect(store.state.duplicateFileIDs.isEmpty)
        #expect(store.state.files[id: twin.id]?.fileURL == twin.fileURL)
    }

    @Test
    func anEmptyNameKeepsTheOldOneAndClosesTheSheet() async {
        let only = file(TestFile.aPhoto, id: 0, size: 1)
        let store = makeStore(state(files: [only]))

        await store.send(.renameChanged(only)) { $0.renamingFile = only }
        await store.send(.renameConfirmed(TestValue.blank)) { $0.renamingFile = nil }
    }

    @Test
    func cancellingARenameChangesNothing() async {
        let only = file(TestFile.aPhoto, id: 0, size: 1)
        let store = makeStore(state(files: [only]))

        await store.send(.renameChanged(only)) { $0.renamingFile = only }
        await store.send(.renameChanged(nil)) { $0.renamingFile = nil }
    }

    @Test
    func theRenamedNameIsWhatGetsUploaded() async {
        let only = file(TestFile.aPhoto, id: 0, size: 1)
        let store = makeStore(state(files: [only]))

        await store.send(.renameChanged(only)) { $0.renamingFile = only }
        await store.send(.renameConfirmed("Holiday.jpg")) {
            $0.files[id: only.id] = PickedFile(id: only.id, fileURL: only.fileURL, fileName: "Holiday.jpg", size: 1)
            $0.renamingFile = nil
        }
        await store.send(.uploadButtonTapped)
        await store.receive(.delegate(.confirmed(
            files: [PickedFile(id: only.id, fileURL: only.fileURL, fileName: "Holiday.jpg", size: 1)],
            destination: TestFolder.inbox
        )))
    }

    @Test
    func renamingToANameAnotherFileHasKeepsBothNamesAndClosesTheSheet() async {
        let first = file(TestFile.aPhoto, id: 0, size: 1)
        let other = file(TestFile.bPhoto, id: 1, size: 2)
        let store = makeStore(state(files: [first, other]))

        await store.send(.renameChanged(other)) { $0.renamingFile = other }
        await store.send(.renameConfirmed(" \(TestFile.aPhoto) ")) { $0.renamingFile = nil }
        #expect(store.state.files.map(\.fileName) == [TestFile.aPhoto, TestFile.bPhoto])
        #expect(store.state.duplicateFileIDs.isEmpty)
    }

    @Test
    func confirmingWithNothingBeingRenamedChangesNothing() async {
        let only = file(TestFile.aPhoto, id: 0, size: 1)
        let store = makeStore(state(files: [only]))

        await store.send(.renameConfirmed("Holiday.jpg"))
    }

    @Test
    func confirmingARenameOfAFileThatWasRemovedChangesNothing() async {
        let first = file(TestFile.aPhoto, id: 0, size: 1)
        let second = file(TestFile.bPhoto, id: 1, size: 2)
        let store = makeStore(state(files: [first, second]))

        await store.send(.renameChanged(first)) { $0.renamingFile = first }
        await store.send(.removeFileButtonTapped(id: first.id)) { $0.files = [second] }
        await store.finish()
        await store.send(.renameConfirmed("Holiday.jpg")) { $0.renamingFileID = nil }
        #expect(store.state.files == [second])
    }
}
