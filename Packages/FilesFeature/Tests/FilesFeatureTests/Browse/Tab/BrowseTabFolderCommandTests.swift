import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

/// The iPad Edit menu acting on the selection of the folder on screen.
@Suite(.isolatedDependencies)
@MainActor
struct BrowseTabFolderCommandTests: MainTabTestSupport {
    private let photo = BrowseFixtures.file(TestFile.aPhoto, in: TestPath.docsLowercase, size: 1)
    private let notes = BrowseFixtures.file(SampleName.notesText, in: TestPath.docsLowercase, size: 1)

    private func tabState(root items: [FileItem], pushing pushed: BrowseFeature.State? = nil) -> BrowseTabFeature
        .State
    {
        var state = BrowseTabFeature.State(serverURL: BrowseTestSupport.serverURL)
        state.root = BrowseFixtures.loadedState("", items: items)
        if let pushed {
            state.path.append(pushed)
        }
        return state
    }

    @Test("Select All outside select mode enters it, then selects every item")
    func selectAllEntersSelectMode() async {
        let store = TestStore(initialState: tabState(root: [photo, notes])) { BrowseTabFeature() }

        await store.send(.commandInVisibleFolder(.selectAll))
        await store.receive(\.root.selectModeToggled) { $0.root.isSelecting = true }
        await store.receive(\.root.selectAllButtonTapped) { $0.root.selectedItemIDs = [photo.id, notes.id] }
    }

    @Test("Select All in a folder with nothing to select leaves select mode off")
    func selectAllInAnEmptyFolder() async {
        let store = TestStore(initialState: tabState(root: [])) { BrowseTabFeature() }

        await store.send(.commandInVisibleFolder(.selectAll))
    }

    @Test("Copy goes to the pushed folder on screen, not the root under it")
    func copyReachesTheVisibleFolder() async {
        var pushed = BrowseFixtures.loadedState(TestPath.docsLowercase, items: [photo, notes])
        pushed.isSelecting = true
        pushed.selectedItemIDs = [photo.id]
        let store = TestStore(initialState: tabState(root: [], pushing: pushed)) { BrowseTabFeature() }
        let id = store.state.path.ids[0]

        // The clipboard is shared state, so its change shows at the first assertion.
        await store.send(.commandInVisibleFolder(.copy)) {
            $0.root.$clipboard.withLock { $0 = FileClipboard(items: [photo], operation: .copy) }
        }
        await store.receive(\.path[id: id].copySelectionButtonTapped) {
            $0.path[id: id]?.clipboardStagedMessage = L10n.Browse.clipboardCopiedOne(TestFile.aPhoto)
            $0.path[id: id]?.isSelecting = false
            $0.path[id: id]?.selectedItemIDs = []
            #if os(iOS)
                $0.path[id: id]?.toast.raise(.clipboardStaged(
                    L10n.Browse.clipboardCopiedOne(TestFile.aPhoto),
                    isInPreview: false
                ))
            #endif
        }
    }

    @Test("Close Inspector closes the pushed folder's inspector and leaves the root alone")
    func closeInspectorReachesTheVisibleFolder() async {
        var pushed = BrowseFixtures.loadedState(TestPath.docsLowercase, items: [photo, notes])
        pushed.inspector.infoItem = photo
        pushed.inspector.infoPhase = .loaded
        let store = TestStore(initialState: tabState(root: [], pushing: pushed)) { BrowseTabFeature() }
        let id = store.state.path.ids[0]

        await store.send(.commandInVisibleFolder(.closeInspector))
        await store.receive(\.path[id: id].inspector.infoDismissed) {
            $0.path[id: id]?.inspector.infoItem = nil
            $0.path[id: id]?.inspector.infoPhase = .idle
        }
    }

    @Test("An Edit menu command outside Browse does nothing")
    func folderCommandOutsideBrowse() async {
        let store = makeStore(makeState { $0.selectedTab = .favorites })

        await store.send(.folderCommandRequested(.copy))
    }
}
