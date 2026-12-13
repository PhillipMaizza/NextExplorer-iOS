import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import NetworkClient
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseTabLaunchFolderTests {
    private enum Constants {
        static let launch = TestPath.mediaPhotos2024
        static let notFound = FilesClientError.server(statusCode: HTTPStatus.notFound.rawValue)
        static let serverError = FilesClientError.server(statusCode: HTTPStatus.internalServerError.rawValue)
    }

    private let serverURL = BrowseTestSupport.serverURL

    private func makeStore(
        configure: @escaping (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<BrowseTabFeature> {
        TestStore(initialState: BrowseTabFeature.State(serverURL: serverURL, launchFolder: Constants.launch)) {
            BrowseTabFeature()
        } withDependencies: {
            $0.filesClient.serverFeatures = { _ in throw FilesClientError.offline }
            configure(&$0)
        }
    }

    @Test("The app opens on the launch folder with every folder above it under it")
    func opensOnTheLaunchFolder() {
        let state = BrowseTabFeature.State(serverURL: serverURL, launchFolder: Constants.launch)
        #expect(state.path.map(\.directoryPath) == [SampleName.media, TestPath.mediaPhotos, Constants.launch])
        #expect(state.pendingLaunchFolder == Constants.launch)
        #expect(BrowseTabFeature.State(serverURL: serverURL).path.isEmpty)
    }

    @Test("A launch folder that is gone falls back one level, then another, up to the top")
    func goneFallsBackToTheNearestFolder() async {
        let store = makeStore()
        let ids = store.state.path.ids

        await store.send(.path(.element(id: ids[2], action: .itemsResponse(.failure(Constants.notFound))))) {
            $0.path[id: ids[2]]?.phase = .failed(Constants.notFound.userMessage)
            $0.path[id: ids[2]]?.listingFailure = .folderMissing
        }
        await store.receive(.path(.element(id: ids[2], action: .delegate(.listingAnswered(.notFound))))) {
            $0.path.removeLast()
            $0.pendingLaunchFolder = TestPath.mediaPhotos
        }
        await store.receive(.delegate(.launchFolderMissing))

        await store.send(.path(.element(id: ids[1], action: .itemsResponse(.failure(Constants.notFound))))) {
            $0.path[id: ids[1]]?.phase = .failed(Constants.notFound.userMessage)
            $0.path[id: ids[1]]?.listingFailure = .folderMissing
        }
        await store.receive(.path(.element(id: ids[1], action: .delegate(.listingAnswered(.notFound))))) {
            $0.path.removeLast()
            $0.pendingLaunchFolder = SampleName.media
        }
        await store.receive(.delegate(.launchFolderMissing))

        await store.send(.path(.element(id: ids[0], action: .itemsResponse(.failure(Constants.notFound))))) {
            $0.path[id: ids[0]]?.phase = .failed(Constants.notFound.userMessage)
            $0.path[id: ids[0]]?.listingFailure = .folderMissing
        }
        await store.receive(.path(.element(id: ids[0], action: .delegate(.listingAnswered(.notFound))))) {
            $0.path.removeAll()
            $0.pendingLaunchFolder = nil
        }
        await store.receive(.delegate(.launchFolderMissing))
    }

    @Test("Any other failure keeps the launch folder on screen and stops falling back")
    func otherFailureKeepsTheFolder() async {
        let store = makeStore()
        let id = store.state.path.ids[2]

        await store.send(.path(.element(id: id, action: .itemsResponse(.failure(Constants.serverError))))) {
            $0.path[id: id]?.listingFailure = .serverProblem(statusCode: HTTPStatus.internalServerError.rawValue)
        }
        await store.receive(.path(.element(id: id, action: .delegate(.listingAnswered(.ok))))) {
            $0.pendingLaunchFolder = nil
        }
        await store.receive(\.path[id: id].offlineListingResolved) {
            $0.path[id: id]?.phase = .failure(Constants.serverError)
        }
    }

    @Test("A folder the user opened is never taken for the launch folder")
    func otherFoldersAreLeftAlone() async {
        let store = makeStore()
        let parentID = store.state.path.ids[1]

        await store.send(.path(.element(id: parentID, action: .itemsResponse(.failure(Constants.notFound))))) {
            $0.path[id: parentID]?.phase = .failed(Constants.notFound.userMessage)
            $0.path[id: parentID]?.listingFailure = .folderMissing
        }
        await store.receive(.path(.element(id: parentID, action: .delegate(.listingAnswered(.notFound)))))
    }

    @Test("A folder above that already failed is asked again, so the fallback keeps walking up")
    func failedParentIsAskedAgain() async {
        let store = makeStore {
            $0.serveEmptyFolders()
            $0.filesClient.browse = { _, _ in throw Constants.notFound }
        }
        let ids = store.state.path.ids

        await store.send(.path(.element(id: ids[1], action: .itemsResponse(.failure(Constants.notFound))))) {
            $0.path[id: ids[1]]?.phase = .failed(Constants.notFound.userMessage)
            $0.path[id: ids[1]]?.listingFailure = .folderMissing
        }
        await store.receive(.path(.element(id: ids[1], action: .delegate(.listingAnswered(.notFound)))))
        await store.send(.path(.element(id: ids[2], action: .itemsResponse(.failure(Constants.notFound))))) {
            $0.path[id: ids[2]]?.phase = .failed(Constants.notFound.userMessage)
            $0.path[id: ids[2]]?.listingFailure = .folderMissing
        }
        await store.receive(.path(.element(id: ids[2], action: .delegate(.listingAnswered(.notFound))))) {
            $0.path.removeLast()
            $0.pendingLaunchFolder = TestPath.mediaPhotos
        }
        await store.receive(.delegate(.launchFolderMissing))
        await store.receive(.path(.element(id: ids[1], action: .refreshButtonTapped))) {
            $0.path[id: ids[1]]?.phase = .loading
            $0.path[id: ids[1]]?.listingFailure = nil
        }
        await store.receive(\.path[id: ids[1]].itemsResponse) {
            $0.path[id: ids[1]]?.phase = .failed(Constants.notFound.userMessage)
            $0.path[id: ids[1]]?.listingFailure = .folderMissing
        }
        await store.receive(.path(.element(id: ids[1], action: .delegate(.listingAnswered(.notFound))))) {
            $0.path.removeLast()
            $0.pendingLaunchFolder = SampleName.media
        }
        await store.receive(.delegate(.launchFolderMissing))
    }
}
