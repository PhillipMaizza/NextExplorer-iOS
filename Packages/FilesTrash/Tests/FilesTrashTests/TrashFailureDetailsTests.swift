import ComposableArchitecture
import CoreModels
import FilesSupport
@testable import FilesTrash
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct TrashFailureDetailsTests {
    @Test
    func detailsButtonShowsAndHidesTheTrashFailureStatus() async {
        let store = TestStore(initialState: TrashFeature.State(serverURL: TestHost.serverURL)) {
            TrashFeature()
        }

        await store.send(.failureDetailsButtonTapped) { $0.failureDetails = .shown }
        await store.send(.failureDetailsButtonTapped) { $0.failureDetails = .hidden }
    }

    @Test
    func detailsButtonShowsAndHidesTheTrashFolderFailureStatus() async {
        let folder = TrashItem(id: TestFile.photo, name: SampleName.photos, isDirectory: true, shareCount: 1)
        let store = TestStore(initialState: TrashFolderFeature.State(serverURL: TestHost.serverURL, item: folder)) {
            TrashFolderFeature()
        }

        await store.send(.failureDetailsButtonTapped) { $0.failureDetails = .shown }
        await store.send(.failureDetailsButtonTapped) { $0.failureDetails = .hidden }
    }
}
