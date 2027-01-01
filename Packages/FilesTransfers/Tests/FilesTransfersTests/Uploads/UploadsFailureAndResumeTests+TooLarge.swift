import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesTransfers
import Foundation
import Localization
import ShareUploads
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

    @Test(
        "A file over the user's maximum is not sent, the next one is, and it can be retried once the maximum is raised"
    )
    func aFileOverTheMaximumWaitsForAHigherOne() async {
        let store = makeStore(state([
            job(TestFile.aText, 0, .queued, size: 1_048_577), job(TestFile.bText, 1, .queued, size: 1_048_576),
        ]))
        store.dependencies.uploadDefaults.loadActive = { UploadDefaults(maxUploadMegabytes: 1) }

        await store.send(.startNextIfIdle) { markFailed(&$0, 0, L10n.Uploads.overLimit) }
        await store.receive(\.startNextIfIdle) { markUploading(&$0, 1) }
        await store.receive(\.uploadResponse) { markCompleted(&$0, 1) }
        await store.receive(\.delegate)
        #expect(uploadCalls.value.map(\.fileName) == [TestFile.bText])

        store.dependencies.uploadDefaults.loadActive = { UploadDefaults() }
        await store.send(.retryButtonTapped(id: UUID(0))) { $0.jobs[id: UUID(0)]?.status = .queued }
        await store.receive(\.startNextIfIdle) { markUploading(&$0, 0) }
        await store.receive(\.uploadResponse) { markCompleted(&$0, 0) }
        await store.receive(\.delegate)
        #expect(uploadCalls.value.map(\.fileName) == [TestFile.bText, TestFile.aText])
    }

    @Test("When every file is over the maximum the queue still ends")
    func aQueueOfOnlyRefusedFilesFinishes() async {
        let store = makeStore(state([job(TestFile.aText, 0, .queued, size: 1_048_577)]))
        store.dependencies.uploadDefaults.loadActive = { UploadDefaults(maxUploadMegabytes: 1) }

        await store.send(.startNextIfIdle) { markFailed(&$0, 0, L10n.Uploads.overLimit) }
        await store.receive(\.delegate.queueFinished)
        #expect(uploadCalls.value.isEmpty)
    }
}
