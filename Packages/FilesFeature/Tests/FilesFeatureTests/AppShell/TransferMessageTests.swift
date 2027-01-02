import CoreModels
@testable import FilesFeature
import FilesSupport
@testable import FilesTransfers
import Foundation
import Testing
import TestUtils

@MainActor
struct TransferMessageTests {
    typealias Message = MainTabFeature.State.TransferMessage

    private func state(_ status: TransferJobStatus, of queue: TransferQueue) -> MainTabFeature.State {
        var state = MainTabFeature.State(serverURL: TestHost.serverURL, user: User.preview)
        let item = FileItem(
            name: SampleName.reportPDF, path: TestFolder.docs, dateModified: MockDate.date, size: 1, kind: TestKind.pdf
        )
        switch queue {
        case .uploads:
            state.uploads.jobs = [UploadsFeature.UploadJob(
                upload: PendingUpload(
                    id: UUID(0), fileURL: URL(filePath: item.name), fileName: item.name, destination: item.path
                ),
                progress: 0,
                status: status
            )]
        case .downloads:
            state.downloadQueue.jobs = [DownloadQueueFeature.DownloadJob(id: UUID(0), item: item, status: status)]
        }
        return state
    }

    @Test("iPhone shows a message once a transfer failed; while one runs its toolbar ring is enough", arguments: [
        (TransferQueue.uploads, true, Message?.none, Message?.some(.running)),
        (.uploads, false, .failed, .failed),
        (.downloads, true, nil, .running),
        (.downloads, false, .failed, .failed),
    ])
    func messages(queue: TransferQueue, isRunning: Bool, onPhone: Message?, onPad: Message?) {
        let state = state(isRunning ? .running : .failed(SampleName.reportPDF), of: queue)

        #expect(state.transferMessage(queue, isRegularLayout: false) == onPhone)
        #expect(state.transferMessage(queue, isRegularLayout: true) == onPad)
    }
}
