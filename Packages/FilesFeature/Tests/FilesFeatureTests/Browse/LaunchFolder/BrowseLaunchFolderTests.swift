import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Localization
import ShareUploads
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseLaunchFolderTests {
    private enum Constants {
        static let renamedPhotos = "Pictures"
    }

    private let launchFolders = LaunchFolderClient.inMemory()
    private let folder = FileItem(
        name: SampleName.photos,
        path: SampleName.media,
        dateModified: MockDate.date,
        size: 0,
        kind: FileItem.directoryKind
    )

    private func makeStore() -> TestStoreOf<BrowseFeature> {
        let state = withDependencies {
            $0.cacheScope.current = { TestAccountID.opaque }
        } operation: {
            BrowseFeature.State(
                serverURL: BrowseTestSupport.serverURL,
                directoryPath: SampleName.media,
                title: SampleName.media
            )
        }
        return TestStore(initialState: state) {
            BrowseFeature()
        } withDependencies: {
            $0.launchFolders = launchFolders
        }
    }

    private var otherFolder: FileItem {
        FileItem(name: SampleName.media, path: "", dateModified: MockDate.date, size: 0, kind: FileItem.directoryKind)
    }

    @Test("Picking a folder as the home folder is handed up, where every folder menu shares one answer")
    func handsTheToggleUp() async {
        let store = makeStore()
        await store.send(.launchFolderToggled(folder))
        await store.receive(.delegate(.tab(.launchFolderToggleRequested(path: folder.id))))
    }

    @Test("The home mark in the title asks for its explanation")
    func asksForTheHomeMarkExplanation() async {
        let store = makeStore()
        await store.send(.launchFolderBadgeTapped)
        await store.receive(.delegate(.tab(.launchFolderInfoRequested)))
    }

    @Test("Only the folder that is the home folder shows the mark")
    func marksOnlyTheHomeFolder() {
        let store = makeStore()
        #expect(!store.state.isLaunchFolderOpen)

        store.state.$launchFolder.withLock { $0 = folder.id }
        #expect(!store.state.isLaunchFolderOpen)

        store.state.$launchFolder.withLock { $0 = otherFolder.id }
        #expect(store.state.isLaunchFolderOpen)
    }

    @Test("Renaming the launch folder keeps it as the launch folder")
    func followsARename() async {
        let store = makeStore()
        store.state.$launchFolder.withLock { $0 = folder.id }
        let renamed = BrowseFixtures.folder(Constants.renamedPhotos, in: SampleName.media)

        await store.send(.renameResponse(.success(BrowseFeature.RenameResult(
            originalID: folder.id,
            renamed: renamed
        )))) {
            $0.$undoStack.withLock { $0 = [FileUndoEntry(.renamed(renamed, previousName: SampleName.photos))] }
            $0.$launchFolder.withLock { $0 = renamed.id }
        }
        await store.receive(\.delegate.contentsChanged)
        await store.receive(.delegate(.renamed))
        #expect(launchFolders.load(TestAccountID.opaque) == renamed.id)

        let entry = FileUndoEntry(.renamed(renamed, previousName: SampleName.photos))
        await store.send(.undoResponse(.success(entry))) {
            $0.$redoStack.withLock { $0 = [entry] }
            $0.$launchFolder.withLock { $0 = folder.id }
            $0.reveal = .select(folder.id)
        }
        await store.receive(.delegate(.directoryContentsChanged))
        await store.receive(.delegate(.tab(.favoritesChanged)))
        await store.receive(.delegate(.contentsChanged(.everything)))
        #expect(launchFolders.load(TestAccountID.opaque) == folder.id)

        await store.send(.redoResponse(.success(entry))) {
            $0.$undoStack.withLock { $0 = [entry, entry] }
            $0.$launchFolder.withLock { $0 = renamed.id }
            $0.reveal = .select(renamed.id)
        }
        await store.receive(.delegate(.directoryContentsChanged))
        await store.receive(.delegate(.tab(.favoritesChanged)))
        await store.receive(.delegate(.contentsChanged(.everything)))
        #expect(launchFolders.load(TestAccountID.opaque) == renamed.id)
    }

    @Test("Moving a folder above the launch folder carries it along")
    func followsAMove() async {
        let store = makeStore()
        store.state.$launchFolder.withLock { $0 = folder.id }
        let outcome = BrowseFeature.TransferOutcome(
            result: TransferResult(
                destination: TestFolder.archive,
                items: [TransferResult.Entry(from: SampleName.media, to: TestPath.archiveMedia)]
            ),
            operation: .move,
            shouldClearClipboard: false
        )

        await store.send(.transfer(.transferResponse(.success(outcome)))) {
            $0.$launchFolder.withLock { $0 = "Archive/Media/Photos" }
        }
        await store.receive(\.transfer.delegate.transferred) {
            $0.transfer.transferSuccessMessage = BrowseFeature.transferSuccessMessage(for: outcome)
            $0.toast.raise(.transferred(BrowseFeature.transferSuccessMessage(for: outcome), canUndo: false))
        }
        await store.receive(.delegate(.directoryContentsChanged))
        await store.receive(.delegate(.contentsChanged(.everything)))
        #expect(launchFolders.load(TestAccountID.opaque) == "Archive/Media/Photos")
    }

    @Test("Kept offline copies and the folder for shared files follow a rename")
    func keptCopiesAndTheShareFolderFollowARename() async {
        let offline = OfflineFileStore.inMemory()
        offline.setPinnedRoots([OfflinePinnedRoot(path: folder.id, isDirectory: true)])
        let uploadDefaults = UploadDefaultsClient.inMemory([
            TestAccountID.opaque: UploadDefaults(folderPath: "\(folder.id)/\(TestFolder.trip)"),
        ])
        let store = makeStore()
        store.dependencies.offlineFileStore = offline
        store.dependencies.uploadDefaults = uploadDefaults
        let renamed = folder.changing(name: Constants.renamedPhotos)

        await store.send(.renameResponse(.success(.init(originalID: folder.id, renamed: renamed)))) {
            $0.$undoStack
                .withLock { $0 = [FileUndoEntry(.renamed(renamed, previousName: SampleName.photos))] }
        }
        await store.receive(\.delegate.contentsChanged)
        await store.receive(.delegate(.renamed))
        await store.finish()

        #expect(offline.pinnedRoots().map(\.path) == [renamed.id])
        #expect(uploadDefaults.load(TestAccountID.opaque).folderPath == "\(renamed.id)/\(TestFolder.trip)")
    }

    @Test("Undoing a move of a folder above the launch folder carries it back")
    func followsAnUndoneMove() {
        let moved = FileItem(
            name: SampleName.media,
            path: TestFolder.archive,
            dateModified: MockDate.date,
            size: 0,
            kind: FileItem.directoryKind
        )
        let moves = BrowseFeature.launchFolderMoves(of: FileUndoEntry(.moved([
            FileUndoEntry.MovedItem(item: moved, originalParent: ""),
        ])))
        #expect(moves.map(\.from) == [SampleName.media])
        #expect(moves.map(\.to) == [TestPath.archiveMedia])
    }
}
