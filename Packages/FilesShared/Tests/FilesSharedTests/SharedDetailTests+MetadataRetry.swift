import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesShared
import FilesShareLinks
import Foundation
import Testing
import TestUtils

extension SharedDetailTests {
    @Test
    func aFileShareWhoseSizeFailedToLoadAsksAgainTheNextTimeItIsNeeded() async {
        let file = roadmap("f", filePath: Constants.filePath)
        let attempts = LockIsolated(0)
        let store = TestStore(initialState: state([file], detail: nil)) { SharedFeature() } withDependencies: {
            $0.filesClient.fetchMetadata = { _, path in
                let attempt = attempts.withValue { value -> Int in
                    value += 1
                    return value
                }
                guard attempt > 1 else { throw FilesClientError.offline }
                return FileMetadata(
                    path: path,
                    name: TestFile.brochurePDF,
                    kind: TestKind.pdf,
                    size: Constants.fileSize,
                    dateModified: MockDate.date,
                    dateCreated: MockDate.date
                )
            }
        }

        await store.send(.shareFileNeeded(file)) { $0.requestedShareFileIDs = [file.id] }
        await store.receive(\.shareFileFailed) { $0.requestedShareFileIDs = [] }
        await store.send(.shareFileNeeded(file)) { $0.requestedShareFileIDs = [file.id] }
        await store.receive(\.shareFileResponse) {
            $0.shareFiles[file.id] = file.fileItem(size: Constants.fileSize, modified: MockDate.date)
        }
    }
}
