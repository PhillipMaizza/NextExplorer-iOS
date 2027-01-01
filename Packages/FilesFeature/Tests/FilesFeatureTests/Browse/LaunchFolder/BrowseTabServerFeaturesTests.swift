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
struct BrowseTabServerFeaturesTests {
    private enum Constants {
        static let office = [TestKind.word]
        static let archives = [TestKind.archive]
        static let serverError = FilesClientError.server(statusCode: HTTPStatus.internalServerError.rawValue)
        static let notFound = FilesClientError.server(statusCode: HTTPStatus.notFound.rawValue)
    }

    private let serverURL = BrowseTestSupport.serverURL
    private let features = ServerFeatures(archiveExtensions: Constants.archives, officeExtensions: Constants.office)

    private func makeStore(
        _ state: BrowseTabFeature.State,
        features: ServerFeatures? = nil,
        answerGate: AsyncGate? = nil
    ) -> TestStoreOf<BrowseTabFeature> {
        TestStore(initialState: state) {
            BrowseTabFeature()
        } withDependencies: {
            $0.jsonCacheStore = .inMemory()
            $0.filesClient.serverFeatures = { _ in
                try await answerGate?.wait()
                guard let features else { throw FilesClientError.offline }
                return features
            }
        }
    }

    private func adopt(_ office: [String], _ archives: [String], in state: inout BrowseTabFeature.State) {
        state.root.officeExtensions = office
        state.root.archiveExtensions = archives
        adoptBelowRoot(office, archives, in: &state)
    }

    private func adoptBelowRoot(
        _ office: [String],
        _ archives: [String],
        in state: inout BrowseTabFeature.State
    ) {
        for id in state.path.ids {
            state.path[id: id]?.officeExtensions = office
            state.path[id: id]?.archiveExtensions = archives
        }
        for index in state.forwardStack.indices {
            state.forwardStack[index].officeExtensions = office
            state.forwardStack[index].archiveExtensions = archives
        }
    }

    @Test("The root's features answer reaches every open folder and every folder kept for Forward", arguments: [
        ([String](), [TestKind.word]),
        ([TestKind.word], []),
    ])
    func answerReachesEveryScreen(stale: [String], fresh: [String]) async {
        var state = BrowseTabFeature.State(serverURL: serverURL, launchFolder: TestPath.mediaPhotos2024)
        state.forwardStack = [BrowseFeature.State(
            serverURL: serverURL,
            directoryPath: TestPath.mediaPhotos2024,
            title: ""
        )]
        adopt(stale, [], in: &state)
        let store = makeStore(state)

        await store.send(.root(.serverFeaturesResponse(ServerFeatures(
            archiveExtensions: Constants.archives,
            officeExtensions: fresh
        )))) {
            $0.root.officeExtensions = fresh
            $0.root.archiveExtensions = Constants.archives
        }
        await store.receive(\.root.delegate.serverFeaturesLoaded) {
            adoptBelowRoot(fresh, Constants.archives, in: &$0)
        }
        await store.receive(\.root.folderSizes.modeAdopted)
    }

    @Test("A folder open below the root learns that Versions is on, so its menu offers it")
    func openFolderLearnsVersions() async {
        let state = BrowseTabFeature.State(serverURL: serverURL, launchFolder: TestPath.mediaPhotos2024)
        let store = makeStore(state)

        await store.send(.root(.serverFeaturesResponse(ServerFeatures(isVersionsEnabled: true)))) {
            $0.root.serverFeatures = .versions
        }
        await store.receive(\.root.delegate.serverFeaturesLoaded) {
            for id in $0.path.ids {
                $0.path[id: id]?.serverFeatures = .versions
            }
        }
        await store.receive(\.root.folderSizes.modeAdopted)
    }

    @Test("Once the root has learned Versions is on, a folder opened later by any route starts with it")
    func laterFoldersStartWithVersions() async {
        let cache = JSONCacheStore.inMemory()
        let store = TestStore(initialState: BrowseTabFeature.State(serverURL: serverURL)) {
            BrowseTabFeature()
        } withDependencies: {
            $0.jsonCacheStore = cache
        }

        await store.send(.root(.serverFeaturesResponse(ServerFeatures(isVersionsEnabled: true)))) {
            $0.root.serverFeatures = .versions
        }
        await store.receive(\.root.delegate.serverFeaturesLoaded)
        await store.receive(\.root.folderSizes.modeAdopted)
        await store.finish()
        let opened = withDependencies { $0.jsonCacheStore = cache } operation: {
            BrowseFeature.State(serverURL: serverURL, directoryPath: TestPath.mediaPhotos2024, title: "")
        }
        #expect(opened.isVersionsEnabled)
    }

    struct LaunchAnswer: Sendable {
        let name: String
        let result: Result<BrowseResult, FilesClientError>
    }

    nonisolated static let answers = [
        LaunchAnswer(
            name: "listed",
            result: .success(BrowseResult(
                items: [],
                access: BrowseTestSupport.readOnlyAccess,
                path: TestPath.mediaPhotos2024
            ))
        ),
        LaunchAnswer(name: "server error", result: .failure(Constants.serverError)),
    ]

    @Test("Opening into a start folder asks for the server's features, since the root never loads", arguments: answers)
    func startFolderAsksForFeatures(_ answer: LaunchAnswer) async {
        let answerGate = AsyncGate()
        let store = makeStore(
            BrowseTabFeature.State(serverURL: serverURL, launchFolder: TestPath.mediaPhotos2024),
            features: features,
            answerGate: answerGate
        )
        let id = store.state.path.ids[2]

        await store.send(.path(.element(id: id, action: .itemsResponse(answer.result)))) {
            switch answer.result {
            case .success:
                $0.path[id: id]?.phase = .loaded
                $0.path[id: id]?.access = BrowseTestSupport.readOnlyAccess
            case .failure:
                $0.path[id: id]?.listingFailure = .serverProblem(statusCode: HTTPStatus.internalServerError.rawValue)
            }
        }
        if case .success = answer.result {
            await store.receive(\.path[id: id].offline.availabilityRequested)
        }
        await store.receive(.path(.element(id: id, action: .delegate(.listingAnswered(.ok))))) {
            $0.pendingLaunchFolder = nil
        }
        if case .failure = answer.result {
            await store.receive(\.path[id: id].offlineListingResolved) {
                $0.path[id: id]?.phase = .failure(Constants.serverError)
            }
        }
        answerGate.open()
        await store.receive(\.root.serverFeaturesResponse) {
            $0.root.officeExtensions = Constants.office
            $0.root.archiveExtensions = Constants.archives
        }
        await store.receive(\.root.delegate.serverFeaturesLoaded) {
            adoptBelowRoot(Constants.office, Constants.archives, in: &$0)
        }
        await store.receive(\.root.folderSizes.modeAdopted)
    }

    @Test("A start folder that is gone, under a folder already shown, still asks for the server's features")
    func goneStartFolderUnderALoadedParentAsks() async {
        let answerGate = AsyncGate()
        var state = BrowseTabFeature.State(serverURL: serverURL, launchFolder: TestPath.mediaPhotos2024)
        state.path[id: state.path.ids[1]]?.phase = .loaded
        let store = makeStore(state, features: features, answerGate: answerGate)
        let id = store.state.path.ids[2]

        await store.send(.path(.element(id: id, action: .itemsResponse(.failure(Constants.notFound))))) {
            $0.path[id: id]?.phase = .failed(Constants.notFound.userMessage)
            $0.path[id: id]?.listingFailure = .folderMissing
        }
        await store.receive(.path(.element(id: id, action: .delegate(.listingAnswered(.notFound))))) {
            $0.path.removeLast()
            $0.pendingLaunchFolder = nil
        }
        await store.receive(.delegate(.launchFolderMissing))
        answerGate.open()
        await store.receive(\.root.serverFeaturesResponse) {
            $0.root.officeExtensions = Constants.office
            $0.root.archiveExtensions = Constants.archives
        }
        await store.receive(\.root.delegate.serverFeaturesLoaded) {
            adoptBelowRoot(Constants.office, Constants.archives, in: &$0)
        }
        await store.receive(\.root.folderSizes.modeAdopted)
    }
}
