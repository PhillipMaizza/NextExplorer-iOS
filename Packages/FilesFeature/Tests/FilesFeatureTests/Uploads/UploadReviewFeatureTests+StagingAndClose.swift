import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import FolderPickerFeature
import Foundation
import Testing
import TestUtils

extension UploadReviewFeatureTests {
    @Test
    func aFailedBatchOnTopOfExistingFilesKeepsThemWithoutAnError() async {
        let a = file(TestFile.aPhoto, id: 0, size: 10)
        let store = makeStore(state(files: [a]), documents: [])

        await store.send(.stage(.documents([URL(fileURLWithPath: "/picked/b.txt")]))) { $0.preparingCount = 1 }
        await store.receive(.stagingBatchFinished(requested: 1, staged: 0)) {
            $0.preparingCount = 0
            $0.skippedCount = 1
        }
        #expect(store.state.files == [a])
        #expect(store.state.staging == .idle)
    }

    @Test
    func aNewPickClearsAPreviousStagingError() async {
        var failed = state()
        failed.staging = .failed
        let a = file(TestFile.aPhoto, id: 0, size: 10)
        let store = makeStore(failed, documents: [a])

        await store.send(.stage(.documents([URL(fileURLWithPath: "/picked/a.jpg")]))) {
            $0.staging = .idle
            $0.preparingCount = 1
        }
        await store.receive(\.filePrepared) {
            $0.files = [a]
            $0.preparingCount = 0
        }
        await store.receive(.stagingBatchFinished(requested: 1, staged: 1))
    }

    @Test
    func pickingNothingDoesNothing() async {
        let store = makeStore(state())

        await store.send(.stage(.documents([])))
        #expect(stagedDocuments.value.isEmpty)
    }

    @Test(arguments: UploadReviewFeature.StagingPhase.allCases, [true, false])
    func theStagingFailureShowsOnlyWhileNoFilesArrived(staging: UploadReviewFeature.StagingPhase, hasFiles: Bool) {
        var review = state(files: hasFiles ? [file(TestFile.aPhoto, id: 0, size: 10)] : [])
        review.staging = staging

        #expect(review.isShowingStagingFailure == (staging == .failed && !hasFiles))
    }

    @Test
    func closingWithNoFilesCancelsImmediately() async {
        let store = makeStore(state())

        await store.send(.cancelTapped)
        await store.receive(.delegate(.cancelled))
    }

    @Test
    func closingWithStagedFilesRaisesTheDiscardConfirmationThenCancels() async {
        let store = makeStore(state(files: [file(TestFile.aPhoto, id: 0, size: 1)]))

        await store.send(.cancelTapped) { $0.isConfirmingCancel = true }
        await store.send(.confirmCancelTapped) { $0.isConfirmingCancel = false }
        await store.receive(.delegate(.cancelled))
    }

    @Test(arguments: [
        UploadReviewFeature.Picker.files, .photos, .camera, .cameraDenied,
    ])
    func pickerStateIsSetAndCleared(_ picker: UploadReviewFeature.Picker) async {
        let store = makeStore(state(files: [file(TestFile.aPhoto, id: 0, size: 1)]))

        await store.send(.pickerChanged(picker)) { $0.picker = picker }
        await store.send(.pickerChanged(nil)) { $0.picker = nil }
    }

    @Test
    func previewOpensOnAFileAndCloses() async {
        let picked = file(TestFile.aPhoto, id: 0, size: 1)
        let store = makeStore(state(files: [picked]))

        await store.send(.previewChanged(picked.id)) { $0.previewedFileID = picked.id }
        await store.send(.previewChanged(nil)) { $0.previewedFileID = nil }
    }

    @Test
    func dismissingTheDiscardConfirmationKeepsTheSheet() async {
        let store = makeStore(state(files: [file(TestFile.aPhoto, id: 0, size: 1)]))

        await store.send(.cancelTapped) { $0.isConfirmingCancel = true }
        await store.send(.cancelConfirmationDismissed) { $0.isConfirmingCancel = false }
    }

    @Test
    func closingWhilePreparingWithNoFilesStillConfirms() async {
        let store = makeStore(state(preparingCount: 2))

        await store.send(.cancelTapped) { $0.isConfirmingCancel = true }
    }

    @Test
    func removingTheLastFileCancelsAndDiscardsIt() async {
        let a = file(TestFile.aPhoto, id: 0, size: 1)
        let store = makeStore(state(files: [a]))

        await store.send(.removeFileTapped(id: UUID(0))) { $0.files = [] }
        await store.receive(.delegate(.cancelled))
        await store.finish()
        #expect(discarded.value == [a.fileURL])
    }

    @Test
    func removingOneOfSeveralFilesDiscardsOnlyThatOneAndKeepsTheSheet() async {
        let a = file(TestFile.aPhoto, id: 0, size: 1)
        let b = file(TestFile.bPhoto, id: 1, size: 2)
        let store = makeStore(state(files: [a, b]))

        await store.send(.removeFileTapped(id: UUID(0))) { $0.files = [b] }
        await store.finish()
        #expect(discarded.value == [a.fileURL])
    }

    @Test
    func removingTheLastFileWhileMoreArePreparingKeepsTheSheetOpen() async {
        let a = file(TestFile.aPhoto, id: 0, size: 1)
        let store = makeStore(state(files: [a], preparingCount: 1))

        await store.send(.removeFileTapped(id: UUID(0))) { $0.files = [] }
        await store.finish()
        #expect(discarded.value == [a.fileURL])
    }

    @Test
    func removingAnUnknownFileChangesNothingAndDiscardsNothing() async {
        let store = makeStore(state(files: [file(TestFile.aPhoto, id: 0, size: 1)]))

        await store.send(.removeFileTapped(id: UUID(5)))
        await store.finish()
        #expect(discarded.value.isEmpty)
    }
}
