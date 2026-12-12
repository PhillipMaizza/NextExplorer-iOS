import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
@testable import FolderPickerFeature
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct DestinationPickerSidebarTests: DestinationPickerTestHelpers {
    private func readOnly() -> FileAccess {
        FileAccess(
            canRead: true,
            canWrite: false,
            canUpload: false,
            canDelete: false,
            canShare: false,
            canDownload: true
        )
    }

    private func moveState(in path: String = SampleName.documents) -> DestinationPickerFeature.State {
        var state = DestinationPickerFeature.State(
            serverURL: serverURL,
            items: [file(TestFile.aText, path: TestFolder.inbox)]
        )
        state.directoryPath = path
        state.phase = .loaded
        state.currentAccess = access()
        return state
    }

    @Test("The sidebar lists My Files first, then the volumes by name, and a click opens one")
    func locationsListMyFilesFirst() async {
        let store = TestStore(initialState: DestinationPickerFeature.State(
            serverURL: serverURL,
            items: [file(TestFile.aText, path: TestFolder.inbox)]
        )) {
            DestinationPickerFeature()
        } withDependencies: {
            $0.filesClient.recentDestinations = { _ in [] }
            $0.filesClient.serverFeatures = { _ in ServerFeatures(isPersonalEnabled: true) }
            $0.filesClient.browse = { _, path in
                BrowseResult(
                    items: path.isEmpty ? [folder(SampleName.media), folder(SampleName.documents), file("x.txt")] : [],
                    access: access(),
                    path: path
                )
            }
        }

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.foldersResponse.success) { finishLoad(&$0, folders: []) }
        await store.receive(\.recentsResponse)
        await store.receive(\.locationsResponse) {
            $0.locations = [
                DestinationPickerFeature.personalSpaceFolder,
                folder(SampleName.documents),
                folder(SampleName.media),
            ]
        }
        await store.send(.locationButtonTapped(SampleName.media)) {
            startLoading(&$0, at: SampleName.media, history: [TestFolder.inbox])
        }
        await store.receive(\.foldersResponse.success) { finishLoad(&$0, folders: []) }
        #expect(store.state.activeLocation == SampleName.media)
        await store.send(.backButtonTapped) { startLoading(&$0, at: TestFolder.inbox, history: []) }
        await store.receive(\.foldersResponse.success) { finishLoad(&$0, folders: []) }
    }

    @Test("A new folder is made where the picker stands and becomes the target")
    func newFolderBecomesTheTarget() async {
        let created = LockIsolated<[String]>([])
        let store = TestStore(initialState: moveState()) {
            DestinationPickerFeature()
        } withDependencies: {
            $0.filesClient.createFolder = { _, path, name in
                created.withValue { $0.append("\(path)/\(name)") }
                return folder(name, path: path)
            }
            $0.filesClient.browse = { [access = access()] _, path in
                BrowseResult(items: [], access: access, path: path)
            }
        }

        await store.send(.newFolderButtonTapped) { $0.newFolder = .init() }
        await store
            .send(.newFolder(.presented(.binding(.set(\.name, "  Archive "))))) { $0.newFolder?.name = "  Archive " }
        await store.send(.newFolderConfirmed) { $0.newFolder?.phase = .loading }
        #if os(macOS)
            await store.receive(\.newFolderResponse.success) {
                $0.newFolder = nil
                $0.folders = [folder(TestFolder.archive, path: SampleName.documents)]
                $0.selectedFolderPath = "\(SampleName.documents)/Archive"
                $0.highlightedRow = "\(SampleName.documents)/Archive"
            }
        #else
            await store.receive(\.newFolderResponse.success) {
                $0.newFolder = nil
                $0.navigationHistory = [SampleName.documents]
                $0.directoryPath = "\(SampleName.documents)/Archive"
                $0.phase = .loading
                $0.currentAccess = nil
            }
            await store.receive(\.foldersResponse.success) {
                $0.phase = .loaded
                $0.currentAccess = access()
            }
        #endif
        #expect(created.value == ["\(SampleName.documents)/Archive"])
        #expect(store.state.transferDestination == "\(SampleName.documents)/Archive")
    }

    @Test(
        "Locations lead the folder the picker opened on, not a folder drilled into or the root",
        arguments: [
            (SampleName.documents, false, true),
            (SampleName.documents, true, false),
            ("", false, false),
        ]
    )
    func locationsSection(path: String, hasDrilled: Bool, expected: Bool) {
        var state = moveState(in: path)
        state.locations = [folder(PersonalSpace.rootPath)]
        state.navigationHistory = hasDrilled ? [TestFolder.inbox] : []
        #expect(state.showsLocationsSection == expected)
    }

    @Test("The reason line says why the folder can't take the items")
    func refusalMessages() {
        var state = moveState(in: TestFolder.inbox)
        #expect(state.refusalMessage == L10n.Browse.destinationPickerAlreadyThere(state.destinationName))
        state.directoryPath = SampleName.documents
        #expect(state.refusalMessage == nil)
        state.currentAccess = readOnly()
        #expect(state.refusalMessage == L10n.Browse.destinationPickerNoRights)
    }

    @Test("A refused new folder keeps the prompt with the reason, and typing clears it")
    func newFolderFailureKeepsThePrompt() async {
        let store = TestStore(initialState: moveState()) {
            DestinationPickerFeature()
        } withDependencies: {
            $0.filesClient.createFolder = { _, _, _ in throw FilesClientError.forbidden(message: nil) }
        }

        await store.send(.newFolderButtonTapped) { $0.newFolder = .init() }
        await store
            .send(.newFolder(.presented(.binding(.set(\.name, TestFolder.archive))))) {
                $0.newFolder?.name = TestFolder.archive
            }
        await store.send(.newFolderConfirmed) { $0.newFolder?.phase = .loading }
        await store.receive(\.newFolderResponse.failure) { $0.newFolder?.phase = .failed(L10n.Error.forbidden) }
        await store.send(.newFolder(.presented(.binding(.set(\.name, "Archives"))))) {
            $0.newFolder?.name = "Archives"
            $0.newFolder?.phase = .idle
        }
    }

    @Test(
        "New Folder needs a real folder, the right to make one and no search on screen",
        arguments: [
            (SampleName.documents, true, "", true),
            ("", true, "", false),
            (SampleName.documents, false, "", false),
            (SampleName.documents, true, "reports", false),
        ]
    )
    func newFolderAvailability(path: String, canCreate: Bool, query: String, expected: Bool) {
        var state = moveState(in: path)
        state.currentAccess = canCreate ? access() : readOnly()
        state.searchQuery = query
        #expect(state.canCreateFolder == expected)
    }

    @Test(
        "The footer names why the folder can't take the items, and nothing while it loads",
        arguments: [
            (TestFolder.inbox, DataPhase.loaded, true, FileClipboard.Refusal?.some(.alreadyThere)),
            (SampleName.documents, .loaded, false, .noRights),
            (SampleName.documents, .loaded, true, nil),
            (TestFolder.inbox, .loading, true, nil),
        ]
    )
    func refusalReasons(path: String, phase: DataPhase, canCreate: Bool, expected: FileClipboard.Refusal?) {
        var state = moveState(in: path)
        state.phase = phase
        state.currentAccess = canCreate ? access() : readOnly()
        #expect(state.refusal == expected)
    }

    @Test("The path bar names a share by its name and the target trail follows a picked row")
    func crumbsUseTheShareName() {
        var state = moveState(in: "share/tok/Reports")
        state.shareName = "Team"
        #expect(state.crumbs.map(\.title) == [L10n.Shared.sharedWithMe, "Team", TestFolder.reports])
        state.selectedFolderPath = "share/tok/Reports/Q3"
        #expect(state.destinationTrail == PathTrail.text("\(L10n.Shared.sharedWithMe)/Team/Reports/Q3"))
        #expect(state.destinationName == "Q3")
        state.selectedFolderPath = nil
        state.directoryPath = TestPath.shareToken
        #expect(state.destinationName == "Team")
    }

    @Test("A recent that is on screen is the highlighted row, not its location")
    func aRecentOnScreenTakesTheHighlight() {
        var state = moveState(in: "\(SampleName.media)/\(SampleName.photos)")
        state.locations = [folder(SampleName.media)]
        #expect(state.activeLocation == SampleName.media)
        state.recents = [state.directoryPath]
        #expect(state.activeLocation == nil)
        state.recents = (1 ... DestinationPickerFeature.State.sidebarRecentLimit).map { "\(SampleName.media)/\($0)" }
            + [state.directoryPath]
        #expect(state.activeLocation == SampleName.media)
    }
}
