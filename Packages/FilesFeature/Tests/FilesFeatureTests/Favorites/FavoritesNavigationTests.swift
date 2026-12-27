import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct FavoritesNavigationTests: FavoritesTestSupport {
    @Test
    func openFolderDelegateFromAPushedScreenPushesAnotherLevel() async {
        let subfolder = FileItem(
            name: "2020",
            path: SampleName.photos,
            dateModified: MockDate.date,
            size: 0,
            kind: FileItem.directoryKind
        )
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.stack.path.append(BrowseFeature.State(
            serverURL: serverURL,
            directoryPath: SampleName.photos,
            title: SampleName.photos
        ))

        let store = TestStore(initialState: state) {
            FavoritesFeature()
        }

        await store.send(.stack(.path(.element(id: 0, action: .delegate(.openFolder(subfolder)))))) {
            $0.stack.path.append(BrowseFeature.State(serverURL: serverURL, directoryPath: "Photos/2020", title: "2020"))
        }
    }

    @Test
    func openPathDelegateFromAPushedScreenForwardsToNavigateToDirectory() async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.stack.path.append(BrowseFeature.State(
            serverURL: serverURL,
            directoryPath: SampleName.photos,
            title: SampleName.photos
        ))

        let store = TestStore(initialState: state) {
            FavoritesFeature()
        }

        // An empty path, because a pushed screen's stack id comes from a generator that a `receive`
        // assertion cannot rewind. What the stack holds after a jump to a real path is covered by
        // directoryOpenRequestedReplacesThePathStackWithASingleLevel.
        await store.send(.stack(.path(.element(id: 0, action: .delegate(.openPath(path: "", title: "Home"))))))
        await store.receive(\.stack.folderJumped) { $0.stack.forwardStack = [$0.stack.path.removeLast()] }
    }

    @Test("A pushed screen's favorites, downloads and Shared requests bubble up as delegates", arguments: [
        (BrowseFeature.Action.Delegate.tab(.favoritesChanged), FavoritesFeature.Action.Delegate.tab(.favoritesChanged)),
        (.openDownloadsButtonTapped, .openDownloadsButtonTapped),
        (.tab(.goToSharedTab), .tab(.goToSharedTab)),
    ])
    func aPushedScreensRequestBubblesUpAsADelegate(
        pushed: BrowseFeature.Action.Delegate,
        delegate: FavoritesFeature.Action.Delegate
    ) async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.stack.path.append(BrowseFeature.State(
            serverURL: serverURL,
            directoryPath: SampleName.photos,
            title: SampleName.photos
        ))

        let store = TestStore(initialState: state) {
            FavoritesFeature()
        }

        await store.send(.stack(.path(.element(id: 0, action: .delegate(pushed)))))
        await store.receive(.stack(.delegate(.browse(pushed))))
        await store.receive(.delegate(delegate))
    }

    @Test
    func directoryOpenRequestedReplacesThePathStackWithASingleLevel() async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.stack.path.append(BrowseFeature.State(
            serverURL: serverURL,
            directoryPath: TestFolder.old,
            title: TestFolder.old
        ))

        let store = TestStore(initialState: state) {
            FavoritesFeature()
        }

        await store.send(.stack(.folderJumped(path: TestFolder.music, title: TestFolder.music))) {
            $0.stack.path = StackState([BrowseFeature.State(
                serverURL: serverURL,
                directoryPath: TestFolder.music,
                title: TestFolder.music
            )])
        }
    }

    @Test
    func directoryOpenRequestedWithAnEmptyPathClearsTheStackForForward() async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.stack.path.append(BrowseFeature.State(
            serverURL: serverURL,
            directoryPath: TestFolder.old,
            title: TestFolder.old
        ))

        let store = TestStore(initialState: state) {
            FavoritesFeature()
        }

        await store.send(.stack(.folderJumped(path: "", title: "Home"))) {
            $0.stack.forwardStack = [$0.stack.path.removeLast()]
        }
    }

    var readOnlyAccess: FileAccess {
        FileAccess(
            canRead: true,
            canWrite: false,
            canUpload: false,
            canDelete: false,
            canShare: false,
            canDownload: true
        )
    }

    func pushedPhotosState() -> FavoritesFeature.State {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.stack.path.append(BrowseFeature.State(
            serverURL: serverURL,
            directoryPath: SampleName.photos,
            title: SampleName.photos
        ))
        state.stack.path.append(BrowseFeature.State(serverURL: serverURL, directoryPath: "Photos/2020", title: "2020"))
        return state
    }

    @Test
    func pathStackRefreshRequestedRefreshesEveryPushedSubfolder() async {
        let state = pushedPhotosState()
        let pathIDs = state.stack.path.ids
        let name = TestFile.capitalNewText
        let refreshed = FileItem(name: name, path: "", dateModified: MockDate.date, size: 0, kind: TestKind.text)
        let access = readOnlyAccess
        let firstGate = AsyncGate()
        let secondGate = AsyncGate()
        let browsed = LockIsolated<[String]>([])

        let store = TestStore(initialState: state) {
            FavoritesFeature()
        } withDependencies: {
            $0.filesClient.browse = { _, path in
                browsed.withValue { $0.append(path) }
                try await (path == SampleName.photos ? firstGate : secondGate).wait()
                return BrowseResult(items: [refreshed], access: access, path: path)
            }
            $0.filesClient.favorites = { _ in throw FilesClientError.offline }
        }

        await store.send(.stack(.refreshAllRequested))
        await store.receive(\.stack.path[id: pathIDs[0]].refreshButtonTapped) {
            $0.stack.path[id: pathIDs[0]]?.phase = .loading
        }
        await store.receive(\.stack.path[id: pathIDs[1]].refreshButtonTapped) {
            $0.stack.path[id: pathIDs[1]]?.phase = .loading
        }
        // Each screen's answer is released in turn so its follow up actions arrive in a fixed order.
        for (index, gate) in [firstGate, secondGate].enumerated() {
            gate.open()
            await store.receive(\.stack.path[id: pathIDs[index]].itemsResponse.success) {
                $0.stack.path[id: pathIDs[index]]?.phase = .loaded
                $0.stack.path[id: pathIDs[index]]?.items = [refreshed]
                $0.stack.path[id: pathIDs[index]]?.access = access
            }
            await store.receive(\.stack.path[id: pathIDs[index]].offline.availabilityRequested)
            await store.receive(.stack(.path(.element(id: pathIDs[index], action: .delegate(.listingAnswered(.ok))))))
            await store.receive(\.stack.path[id: pathIDs[index]].offline.offlineAvailabilityComputed)
        }
        await store.finish()

        #expect(Set(browsed.value) == [SampleName.photos, "Photos/2020"])
    }

    @Test
    func pathStackRefreshRequestedWithNoPushedScreensDoesNothing() async {
        let store = TestStore(initialState: FavoritesFeature.State(serverURL: serverURL)) {
            FavoritesFeature()
        }

        await store.send(.stack(.refreshAllRequested))
    }

    @Test
    func enclosingFolderFromAFavoritesOwnFolderReturnsToTheListAndForwardReopensIt() async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        let folder = BrowseFeature.State(
            serverURL: serverURL,
            directoryPath: "Docs/Work",
            title: TestFolder.work
        )
        state.stack.path.append(folder)
        let store = TestStore(initialState: state) { FavoritesFeature() }

        await store.send(.stack(.goToEnclosingFolder)) {
            $0.stack.path.removeLast()
            $0.stack.forwardStack = [folder]
        }
        await store.send(.stack(.goForward)) {
            $0.stack.forwardStack = []
            $0.stack.path.append(folder)
        }
    }

    @Test("A file found by search opens in a preview of its own, its kept copy when there is one")
    func aFileResultOpensInAPreviewHost() async {
        let result = SearchResultItem(name: TestFile.aPhoto, path: SampleName.photos, kind: SearchResultItem.fileKind)
        let kept = FileItem(
            name: TestFile.aPhoto,
            path: SampleName.photos,
            dateModified: MockDate.date.addingTimeInterval(-600),
            size: 2_048,
            kind: TestKind.photo
        )
        let store = TestStore(initialState: FavoritesFeature.State(serverURL: serverURL)) {
            FavoritesFeature()
        } withDependencies: {
            $0.date = .constant(MockDate.date)
            $0.offlineFileStore = .inMemory(copyMetadata: [
                kept.id: OfflineCopyMetadata(dateModified: kept.dateModified, size: kept.size),
            ])
        }

        await store.send(.searchResultButtonTapped(result))
        await store.receive(\.previewCover.opened) {
            $0.previewCover.host = .previewHost(for: kept, serverURL: serverURL, folderTitle: SampleName.photos)
        }
        await store.receive(\.previewCover.host.rowButtonTapped)
        await store.receive(\.previewCover.host.preview.opened)
        await store.send(.previewCover(.host(.presented(.previewDismissed))))
        await store.receive(.previewCover(.host(.presented(.preview(.dismissed))))) {
            $0.previewCover.host?.preview.previewItem = nil
        }
        await store.receive(.previewCover(.host(.presented(.preview(.delegate(.closed))))))
        await store.receive(.previewCover(.host(.presented(.delegate(.previewClosed))))) {
            $0.previewCover.host = nil
        }
    }
}
