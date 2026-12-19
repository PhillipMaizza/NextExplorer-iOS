import ComposableArchitecture
import CoreModels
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
        static let account = "account"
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
            $0.cacheScope.current = { Constants.account }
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

    @Test("Open at Launch picks the folder for this account; choosing it again stops it")
    func toggles() async {
        let store = makeStore()

        await store.send(.launchFolderToggled(folder)) {
            $0.$launchFolder.withLock { $0 = folder.id }
            $0.launchFolderNotice = L10n.Browse.launchFolderSet(SampleName.photos)
            $0.toast.raise(.success(L10n.Browse.launchFolderSet(SampleName.photos)))
        }
        #expect(launchFolders.load(Constants.account) == folder.id)

        await store.send(.launchFolderToggled(folder)) {
            $0.$launchFolder.withLock { $0 = nil }
            $0.launchFolderNotice = nil
        }
        #expect(launchFolders.load(Constants.account) == nil)
    }

    private var otherFolder: FileItem {
        FileItem(name: SampleName.media, path: "", dateModified: MockDate.date, size: 0, kind: FileItem.directoryKind)
    }

    @Test("Picking a new launch folder while one is set asks first, and the old one stays until confirmed")
    func asksBeforeReplacing() async {
        let store = makeStore()
        await store.send(.launchFolderToggled(folder)) {
            $0.$launchFolder.withLock { $0 = folder.id }
            $0.launchFolderNotice = L10n.Browse.launchFolderSet(SampleName.photos)
            $0.toast.raise(.success(L10n.Browse.launchFolderSet(SampleName.photos)))
        }

        await store.send(.launchFolderToggled(otherFolder)) {
            $0.launchFolderPrompt = .change(LaunchFolderChange(old: folder.id, new: otherFolder.id))
        }
        #expect(launchFolders.load(Constants.account) == folder.id)

        await store.send(.launchFolderChangeConfirmed) {
            $0.launchFolderPrompt = nil
            $0.$launchFolder.withLock { $0 = otherFolder.id }
            $0.launchFolderNotice = L10n.Browse.launchFolderSet(SampleName.media)
            $0.toast.raise(.success(L10n.Browse.launchFolderSet(SampleName.media)))
        }
        #expect(launchFolders.load(Constants.account) == otherFolder.id)
    }

    @Test("Leaving the old launch folder keeps it and closes the question")
    func leavesTheOldOne() async {
        let store = makeStore()
        await store.send(.launchFolderToggled(folder)) {
            $0.$launchFolder.withLock { $0 = folder.id }
            $0.launchFolderNotice = L10n.Browse.launchFolderSet(SampleName.photos)
            $0.toast.raise(.success(L10n.Browse.launchFolderSet(SampleName.photos)))
        }
        await store.send(.launchFolderToggled(otherFolder)) {
            $0.launchFolderPrompt = .change(LaunchFolderChange(old: folder.id, new: otherFolder.id))
        }

        await store.send(.launchFolderChangeCancelled) { $0.launchFolderPrompt = nil }
        #expect(launchFolders.load(Constants.account) == folder.id)
    }

    @Test("The home mark in the title opens its explanation, and closing it hides it again")
    func explainsTheHomeMark() async {
        let store = makeStore()
        await store.send(.launchFolderBadgeTapped) { $0.launchFolderPrompt = .info }
        await store.send(.launchFolderInfoDismissed) { $0.launchFolderPrompt = nil }
    }

    @Test("Only the folder that is the home folder shows the mark")
    func marksOnlyTheHomeFolder() async {
        let store = makeStore()
        #expect(!store.state.isLaunchFolderOpen)

        await store.send(.launchFolderToggled(folder)) {
            $0.$launchFolder.withLock { $0 = folder.id }
            $0.launchFolderNotice = L10n.Browse.launchFolderSet(SampleName.photos)
            $0.toast.raise(.success(L10n.Browse.launchFolderSet(SampleName.photos)))
        }
        #expect(!store.state.isLaunchFolderOpen)

        await store.send(.launchFolderToggled(otherFolder)) {
            $0.launchFolderPrompt = .change(LaunchFolderChange(old: folder.id, new: otherFolder.id))
        }
        await store.send(.launchFolderChangeConfirmed) {
            $0.launchFolderPrompt = nil
            $0.$launchFolder.withLock { $0 = otherFolder.id }
            $0.launchFolderNotice = L10n.Browse.launchFolderSet(SampleName.media)
            $0.toast.raise(.success(L10n.Browse.launchFolderSet(SampleName.media)))
        }
        #expect(store.state.isLaunchFolderOpen)
    }

    @Test("Confirming with nothing asked does nothing")
    func confirmingNothingDoesNothing() async {
        let store = makeStore()
        await store.send(.launchFolderChangeConfirmed)
    }

    @Test("Renaming the launch folder keeps it as the launch folder")
    func followsARename() async {
        let store = makeStore()
        await store.send(.launchFolderToggled(folder)) {
            $0.$launchFolder.withLock { $0 = folder.id }
            $0.launchFolderNotice = L10n.Browse.launchFolderSet(SampleName.photos)
            $0.toast.raise(.success(L10n.Browse.launchFolderSet(SampleName.photos)))
        }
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
        #expect(launchFolders.load(Constants.account) == renamed.id)

        let entry = FileUndoEntry(.renamed(renamed, previousName: SampleName.photos))
        await store.send(.undoResponse(.success(entry))) {
            $0.$redoStack.withLock { $0 = [entry] }
            $0.$launchFolder.withLock { $0 = folder.id }
            $0.reveal = .select(folder.id)
        }
        await store.receive(.delegate(.directoryContentsChanged))
        await store.receive(.delegate(.favoritesChanged))
        await store.receive(.delegate(.contentsChanged(.everything)))
        #expect(launchFolders.load(Constants.account) == folder.id)

        await store.send(.redoResponse(.success(entry))) {
            $0.$undoStack.withLock { $0 = [entry, entry] }
            $0.$launchFolder.withLock { $0 = renamed.id }
            $0.reveal = .select(renamed.id)
        }
        await store.receive(.delegate(.directoryContentsChanged))
        await store.receive(.delegate(.favoritesChanged))
        await store.receive(.delegate(.contentsChanged(.everything)))
        #expect(launchFolders.load(Constants.account) == renamed.id)
    }

    @Test("Moving a folder above the launch folder carries it along")
    func followsAMove() async {
        let store = makeStore()
        await store.send(.launchFolderToggled(folder)) {
            $0.$launchFolder.withLock { $0 = folder.id }
            $0.launchFolderNotice = L10n.Browse.launchFolderSet(SampleName.photos)
            $0.toast.raise(.success(L10n.Browse.launchFolderSet(SampleName.photos)))
        }
        let outcome = BrowseFeature.TransferOutcome(
            result: TransferResult(
                destination: TestFolder.archive,
                items: [TransferResult.Entry(from: SampleName.media, to: "Archive/Media")]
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
        #expect(launchFolders.load(Constants.account) == "Archive/Media/Photos")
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
        #expect(moves.map(\.to) == ["Archive/Media"])
    }
}
