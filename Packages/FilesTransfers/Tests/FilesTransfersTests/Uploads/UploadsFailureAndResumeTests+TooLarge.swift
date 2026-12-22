import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesTransfers
import Foundation
import Testing
import TestUtils

extension UploadsFailureAndResumeTests {
    @Test("A file the server calls too large is out for good: it cannot be sent again, only taken off the list")
    func aTooLargeUploadIsRejected() async {
        let message = "File too large"
        let store = makeStore(
            state([job(TestFile.aText, 0, .queued)]),
            upload: { _, _ in throw FilesClientError.serverMessage(statusCode: 413, message: message) }
        )

        await store.send(.startNextIfIdle) { markUploading(&$0, 0) }
        await store.receive(\.uploadResponse) { $0.jobs[id: UUID(0)]?.status = .rejected(message) }
        await store.receive(\.delegate)
        await store.send(.retryButtonTapped(id: UUID(0)))
        await store.send(.retryAllFailedButtonTapped)
        await store.finish()
        #expect(uploadCalls.value.count == 1)
    }
}
