import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
@testable import FilesTrash
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct TrashFolderFeatureTests {
    private let folder = TrashItem(id: "t2", name: SampleName.photos, isDirectory: true, shareCount: 1)
    private let summer = TrashEntry(name: "Summer", isDirectory: true, shareCount: 1)
    private let beach = TrashEntry(name: SampleName.beachJPG)
    private let itinerary = TrashEntry(name: "itinerary.md")

    private func store(configure: (inout DependencyValues) -> Void = { _ in }) -> TestStoreOf<TrashFolderFeature> {
        TestStore(initialState: TrashFolderFeature.State(serverURL: TestHost.serverURL, item: folder)) {
            TrashFolderFeature()
        } withDependencies: {
            configure(&$0)
        }
    }

    private func listing(_ path: String, _ entries: [TrashEntry]) -> TrashFolderListing {
        TrashFolderListing(item: folder, path: path, entries: entries)
    }

    @Test("The folder lists its top, walks into a subfolder and back up")
    func walk() async {
        let folder = folder
        let summer = summer
        let beach = beach
        let store = store {
            $0.filesClient.fetchTrashEntries = { _, id, path in
                #expect(id == "t2")
                return TrashFolderListing(item: folder, path: path, entries: path.isEmpty ? [summer] : [beach])
            }
        }

        await store.send(.task) { $0.phase = .loading }
        await store.receive(\.loadResponse) {
            $0.phase = .loaded
            $0.entries = [summer]
        }
        await store.send(.entryButtonTapped(summer)) {
            $0.path = "Summer"
            $0.phase = .loading
            $0.entries = []
        }
        await store.receive(\.loadResponse) {
            $0.phase = .loaded
            $0.entries = [beach]
        }
        #expect(store.state.title == "Summer")
        await store.send(.upButtonTapped) {
            $0.path = ""
            $0.phase = .loading
            $0.entries = []
        }
        await store.receive(\.loadResponse) {
            $0.phase = .loaded
            $0.entries = [summer]
        }
        #expect(store.state.title == SampleName.photos)
    }

    @Test("Crumbs name the deleted folder and each subfolder, and a crumb jumps back to its level")
    func crumbsJumpToTheirLevel() async {
        let folder = folder
        let summer = summer
        var state = TrashFolderFeature.State(serverURL: TestHost.serverURL, item: folder)
        state.path = "Summer/Day 1"
        state.phase = .loaded
        #expect(state.crumbs == [
            PathCrumb(title: SampleName.photos, path: ""),
            PathCrumb(title: "Summer", path: "Summer"),
            PathCrumb(title: "Day 1", path: "Summer/Day 1"),
        ])
        let store = TestStore(initialState: state) {
            TrashFolderFeature()
        } withDependencies: {
            $0.filesClient.fetchTrashEntries = { _, _, path in
                TrashFolderListing(item: folder, path: path, entries: [summer])
            }
        }

        await store.send(.crumbButtonTapped(path: "Summer/Day 1"))
        await store.send(.crumbButtonTapped(path: "")) {
            $0.path = ""
            $0.phase = .loading
        }
        await store.receive(\.loadResponse) {
            $0.phase = .loaded
            $0.entries = [summer]
        }
    }

    @Test("Select All picks every entry, and once all are picked it clears them")
    func selectAllTogglesEveryEntry() async {
        var state = TrashFolderFeature.State(serverURL: TestHost.serverURL, item: folder)
        state.entries = [beach, itinerary]
        state.mode = .selecting
        state.selectedNames = [beach.id]
        let store = TestStore(initialState: state) { TrashFolderFeature() }

        await store.send(.selectAllButtonTapped) { $0.selectedNames = [beach.id, itinerary.id] }
        await store.send(.selectAllButtonTapped) { $0.selectedNames = [] }
    }

    @Test("Select All over an empty folder picks nothing")
    func selectAllInAnEmptyFolder() async {
        var state = TrashFolderFeature.State(serverURL: TestHost.serverURL, item: folder)
        state.mode = .selecting
        let store = TestStore(initialState: state) { TrashFolderFeature() }

        await store.send(.selectAllButtonTapped)
    }

    @Test("An answer for a folder no longer shown is dropped")
    func staleAnswerIsDropped() async {
        var state = TrashFolderFeature.State(serverURL: TestHost.serverURL, item: folder)
        state.path = "Summer"
        state.phase = .loading
        let store = TestStore(initialState: state) { TrashFolderFeature() }

        await store.send(.loadResponse(path: "", .success(listing("", [summer]))))
        await store.send(.loadResponse(path: "", .failure(.offline)))
    }

    @Test("A failed listing says the folder could not be opened")
    func loadFailure() async {
        let store = store { $0.filesClient.fetchTrashEntries = { _, _, _ in
            throw FilesClientError.server(statusCode: 404)
        } }

        await store.send(.task) { $0.phase = .loading }
        await store.receive(\.loadResponse) { $0.phase = .failed(L10n.Trash.folderLoadFailed) }
    }

    @Test("Restoring chosen entries names them by their path inside the folder, then reloads and tells the trash")
    func restoreEntries() async {
        var state = TrashFolderFeature.State(serverURL: TestHost.serverURL, item: folder)
        state.path = "Summer"
        state.phase = .loaded
        state.entries = [beach, itinerary]
        let folder = folder
        let store = TestStore(initialState: state) {
            TrashFolderFeature()
        } withDependencies: {
            $0.filesClient.restoreTrash = { _, target, _, shares, _ in
                #expect(target == .entries(itemID: "t2", paths: ["Summer/beach.jpg", "Summer/itinerary.md"]))
                #expect(shares == .drop)
                return TrashActionResult(items: [
                    .init(key: "Summer/beach.jpg", status: .restored),
                    .init(key: "Summer/itinerary.md", status: .restored),
                ])
            }
            $0.filesClient
                .fetchTrashEntries = { _, _, path in TrashFolderListing(item: folder, path: path, entries: []) }
        }

        await store.send(.restoreButtonTapped([beach, itinerary]))
        await store.receive(\.restore.restore) { $0.restore.phase = .inPlace }
        await store.receive(\.restore.response.success) {
            $0.restore.phase = .idle
            $0.restore.notice = TrashNotice(title: L10n.Trash.restored(2), reason: nil, kind: .success, sequence: 1)
        }
        await store.receive(.restore(.delegate(.finished))) {
            $0.phase = .loading
            $0.entries = []
        }
        await store.receive(.delegate(.restored(isWholeFolder: false)))
        await store.receive(\.loadResponse) { $0.phase = .loaded }
    }

    @Test("Restore Whole Folder restores the item itself and closes the folder")
    func restoreWholeFolder() async {
        var state = TrashFolderFeature.State(serverURL: TestHost.serverURL, item: folder)
        state.phase = .loaded
        let store = TestStore(initialState: state) {
            TrashFolderFeature()
        } withDependencies: {
            $0.filesClient.restoreTrash = { _, target, _, shares, _ in
                #expect(target == .items(["t2"]))
                #expect(shares == .restore)
                return TrashActionResult(items: [.init(key: "t2", status: .restored)])
            }
        }

        await store.send(.restoreFolderButtonTapped) { $0.mode = .restoringWholeFolder }
        await store.receive(\.restore.restore) {
            $0.restore.awaitingShareChoice = .init(target: .items(["t2"]), destination: nil, shareCount: 1)
        }
        await store.send(.restore(.shareChoiceMade(.restore))) {
            $0.restore.awaitingShareChoice = nil
            $0.restore.phase = .inPlace
        }
        await store.receive(\.restore.response.success) {
            $0.restore.phase = .idle
            $0.restore.notice = TrashNotice(title: L10n.Trash.restored(1), reason: nil, kind: .success, sequence: 1)
        }
        await store.receive(.restore(.delegate(.finished))) { $0.mode = .browsing }
        await store.receive(.delegate(.restored(isWholeFolder: true)))
    }

    @Test("Dismissing the share choice of Restore Whole Folder leaves the folder browsing, not restoring")
    func dismissedWholeFolderRestore() async {
        var state = TrashFolderFeature.State(serverURL: TestHost.serverURL, item: folder)
        state.phase = .loaded
        let store = TestStore(initialState: state) {
            TrashFolderFeature()
        }

        await store.send(.restoreFolderButtonTapped) { $0.mode = .restoringWholeFolder }
        await store.receive(\.restore.restore) {
            $0.restore.awaitingShareChoice = .init(target: .items(["t2"]), destination: nil, shareCount: 1)
        }
        await store.send(.restore(.shareChoiceDismissed)) {
            $0.restore.awaitingShareChoice = nil
            $0.mode = .browsing
        }
    }

    @Test("A text entry opens by its path inside the folder")
    func textEntry() async {
        var state = TrashFolderFeature.State(serverURL: TestHost.serverURL, item: folder)
        state.path = "Summer"
        state.phase = .loaded
        let store = TestStore(initialState: state) {
            TrashFolderFeature()
        } withDependencies: {
            $0.filesClient.fetchTrashText = { _, _, path in
                #expect(path == "Summer/itinerary.md")
                throw FilesClientError.serverMessage(statusCode: 400, message: "Too large")
            }
        }

        await store.send(.entryButtonTapped(itinerary)) {
            $0.text = .loading(.init(itemID: folder.id, path: "Summer/itinerary.md", name: "itinerary.md"))
        }
        await store.receive(\.textResponse.failure) {
            $0.text = .closed
            $0.notice = TrashNotice(title: "Too large", reason: nil, kind: .failure, sequence: 1)
        }
    }

    @Test("The text page follows its entry and closes once a reload no longer lists it", arguments: [true, false])
    func textPageClosesWhenItsEntryLeaves(isStillThere: Bool) async {
        var state = TrashFolderFeature.State(serverURL: TestHost.serverURL, item: folder)
        state.phase = .loaded
        state.entries = [itinerary, beach]
        state.text = .loaded(
            .init(itemID: folder.id, path: itinerary.name, name: itinerary.name),
            TrashText(name: itinerary.name, content: "plan")
        )
        #expect(state.openedEntry == itinerary)
        let store = TestStore(initialState: state) { TrashFolderFeature() }

        let entries = isStillThere ? [itinerary] : [beach]
        await store.send(.loadResponse(path: "", .success(listing("", entries)))) {
            $0.entries = IdentifiedArray(uniqueElements: entries)
            if !isStillThere {
                $0.text = .closed
            }
        }
    }
}

extension TrashFolderFeatureTests {
    @Test("Ticking an entry selects it and ticking it again clears it")
    func selectionToggles() async {
        let store = TestStore(initialState: TrashFolderFeature.State(serverURL: TestHost.serverURL, item: folder)) {
            TrashFolderFeature()
        }

        await store.send(.selectionToggled("a")) { $0.selectedNames = ["a"] }
        await store.send(.selectionToggled("b")) { $0.selectedNames = ["a", "b"] }
        await store.send(.selectionToggled("a")) { $0.selectedNames = ["b"] }
    }
}
