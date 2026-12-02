import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct TrashFolderModeTests {
    typealias Mode = TrashFolderFeature.State.Mode

    private enum Constants {
        static let chosen: Set<TrashEntry.ID> = [TestFile.photo]
    }

    private let folder = TrashItem(id: "t2", name: TestFolder.photos, isDirectory: true, shareCount: 1)

    private func store(_ mode: Mode, isRestoring: Bool = false) -> TestStoreOf<TrashFolderFeature> {
        var state = TrashFolderFeature.State(serverURL: TestHost.serverURL, item: folder)
        state.phase = .loaded
        state.mode = mode
        state.selectedNames = Constants.chosen
        if isRestoring {
            state.restore.phase = .inPlace
        }
        let folder = folder
        return TestStore(initialState: state) {
            TrashFolderFeature()
        } withDependencies: {
            $0.filesClient
                .fetchTrashEntries = { _, _, path in TrashFolderListing(item: folder, path: path, entries: []) }
        }
    }

    @Test("Only the selecting mode reads as selecting", arguments: [
        (Mode.browsing, false),
        (.selecting, true),
        (.restoringWholeFolder, false),
    ])
    func readings(mode: Mode, isSelecting: Bool) {
        var state = TrashFolderFeature.State(serverURL: TestHost.serverURL, item: folder)
        state.mode = mode

        #expect(state.isSelecting == isSelecting)
    }

    @Test("Select flips browsing and selecting with a fresh choice, and waits out a whole folder restore", arguments: [
        (Mode.browsing, Mode.selecting),
        (.selecting, .browsing),
        (.restoringWholeFolder, .restoringWholeFolder),
    ])
    func selectModeToggled(from: Mode, expected: Mode) async {
        let store = store(from)

        if from == expected {
            await store.send(.selectModeToggled)
        } else {
            await store.send(.selectModeToggled) {
                $0.mode = expected
                $0.selectedNames = []
            }
        }
    }

    @Test("Restore Whole Folder starts from any mode, but never over a restore already running", arguments: [
        Mode.browsing,
        .selecting,
        .restoringWholeFolder,
    ], [false, true])
    func restoreFolderTapped(from: Mode, isRestoring: Bool) async {
        let store = store(from, isRestoring: isRestoring)

        guard !isRestoring else {
            await store.send(.restoreFolderTapped)
            return
        }
        if from == .restoringWholeFolder {
            await store.send(.restoreFolderTapped)
        } else {
            await store.send(.restoreFolderTapped) { $0.mode = .restoringWholeFolder }
        }
        await store.receive(\.restore.restore) {
            $0.restore.awaitingShareChoice = .init(target: .items(["t2"]), destination: nil, shareCount: 1)
        }
    }

    @Test("A finished restore closes the folder only after Restore Whole Folder, else it reloads", arguments: [
        (Mode.browsing, false),
        (.selecting, false),
        (.restoringWholeFolder, true),
    ])
    func restoreFinished(from: Mode, isWholeFolder: Bool) async {
        let store = store(from)

        await store.send(.restore(.delegate(.finished))) {
            $0.mode = .browsing
            $0.selectedNames = []
            if !isWholeFolder {
                $0.phase = .loading
            }
        }
        await store.receive(.delegate(.restored(isWholeFolder: isWholeFolder)))
        if !isWholeFolder {
            await store.receive(\.loadResponse) { $0.phase = .loaded }
        }
    }

    @Test("Dismissing the share choice ends only a whole folder restore", arguments: [
        (Mode.browsing, Mode.browsing),
        (.selecting, .selecting),
        (.restoringWholeFolder, .browsing),
    ])
    func shareChoiceDismissed(from: Mode, expected: Mode) async {
        let store = store(from)

        if from == expected {
            await store.send(.restore(.shareChoiceDismissed))
        } else {
            await store.send(.restore(.shareChoiceDismissed)) { $0.mode = expected }
        }
    }
}
