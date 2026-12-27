import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct CloseInspectorRequestTests {
    private let notes = BrowseFixtures.file(SampleName.notesText, in: TestPath.docsLowercase, size: 1)

    private func pushed() -> BrowseFeature.State {
        var screen = BrowseFeature.State(
            serverURL: TestHost.serverURL,
            directoryPath: TestPath.docsLowercase,
            title: TestPath.docsLowercase
        )
        screen.inspector.infoItem = notes
        screen.inspector.infoPhase = .loaded
        return screen
    }

    @Test("Favorites closes its own inspector when no folder is pushed")
    func favoritesClosesItsOwnInspector() async {
        var state = FavoritesFeature.State(serverURL: TestHost.serverURL)
        state.inspector.infoItem = notes
        state.inspector.infoPhase = .loaded
        let store = TestStore(initialState: state) { FavoritesFeature() }

        await store.send(.closeInspectorRequested)
        await store.receive(\.inspector.infoDismissed) {
            $0.inspector.infoItem = nil
            $0.inspector.infoPhase = .idle
        }
        await store.send(.closeInspectorRequested)
        await store.receive(\.inspector.infoDismissed)
    }

    @Test("Favorites closes the inspector of the folder on top when one is pushed, and keeps its own")
    func favoritesClosesThePushedFoldersInspector() async {
        var state = FavoritesFeature.State(serverURL: TestHost.serverURL)
        state.inspector.infoItem = notes
        state.inspector.infoPhase = .loaded
        state.stack.path.append(pushed())
        let store = TestStore(initialState: state) { FavoritesFeature() }

        await store.send(.closeInspectorRequested)
        await store.receive(\.stack.path[id: 0].inspector.infoDismissed) {
            $0.stack.path[id: 0]?.inspector.infoItem = nil
            $0.stack.path[id: 0]?.inspector.infoPhase = .idle
        }
    }

    @Test("Offline clears its table selection when no folder is pushed")
    func offlineClearsItsSelection() async {
        var state = OfflineTabFeature.State(serverURL: TestHost.serverURL)
        state.tableSelection = [SampleName.notesText]
        let store = TestStore(initialState: state) { OfflineTabFeature() }

        await store.send(.closeInspectorRequested) { $0.tableSelection = [] }
        await store.send(.closeInspectorRequested)
    }

    @Test("Offline closes the inspector of the folder on top when one is pushed, and keeps its selection")
    func offlineClosesThePushedFoldersInspector() async {
        var state = OfflineTabFeature.State(serverURL: TestHost.serverURL)
        state.tableSelection = [SampleName.notesText]
        state.stack.path.append(pushed())
        let store = TestStore(initialState: state) { OfflineTabFeature() }

        await store.send(.closeInspectorRequested)
        await store.receive(\.stack.path[id: 0].inspector.infoDismissed) {
            $0.stack.path[id: 0]?.inspector.infoItem = nil
            $0.stack.path[id: 0]?.inspector.infoPhase = .idle
        }
    }
}
