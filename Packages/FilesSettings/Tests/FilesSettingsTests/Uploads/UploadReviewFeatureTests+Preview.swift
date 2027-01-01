import ComposableArchitecture
import CoreModels
@testable import FilesSettings
import Testing
import TestUtils

extension UploadReviewFeatureTests {
    @Test("Showing a file in the review preview, then closing it, tracks the previewed file")
    func thePreviewedFileFollowsTheSelection() async {
        let a = file(TestFile.aPhoto, id: 0, size: 10)
        let store = makeStore(state(files: [a]))

        await store.send(.previewChanged(a.id)) { $0.previewedFileID = a.id }
        await store.send(.previewChanged(nil)) { $0.previewedFileID = nil }
    }
}
