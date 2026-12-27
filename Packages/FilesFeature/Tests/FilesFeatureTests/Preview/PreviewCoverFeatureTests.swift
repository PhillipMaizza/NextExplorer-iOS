import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
@testable import FilesPreview
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct PreviewCoverFeatureTests {
    private let item = BrowseFixtures.file(TestFile.letter, size: 4096)

    private var host: BrowseFeature.State {
        .previewHost(for: item, serverURL: BrowseTestSupport.serverURL, folderTitle: SampleName.documents)
    }

    private func makeStore(open: Bool = true) -> TestStoreOf<PreviewCoverFeature> {
        TestStore(initialState: PreviewCoverFeature.State(host: open ? host : nil)) {
            PreviewCoverFeature()
        } withDependencies: {
            $0.filesClient.downloadRawFile = { _, _ in throw FilesClientError.sessionExpired }
        }
    }

    @Test("Opening shows the host and taps the file inside it")
    func openingShowsTheHostAndTapsTheFile() async {
        let store = makeStore(open: false)
        let opened = host

        await store.send(.opened(opened, item: item)) {
            $0.host = opened
        }
        await store.receive(\.host.rowButtonTapped)
        await store.receive(\.host.preview.opened) {
            $0.host?.preview.previewPhase = .loading
        }
        await store.receive(.host(.presented(.preview(.previewFileResponse(.failure(.sessionExpired)))))) {
            $0.host?.preview.previewPhase = .failed(FilesClientError.sessionExpired.userMessage)
        }
    }

    @Test("View in Shared closes the host and asks for the Shared tab")
    func viewSharesClosesTheHost() async {
        let store = makeStore()

        await store.send(.viewSharesButtonTapped) {
            $0.host = nil
        }
        await store.receive(\.delegate.goToSharedTab)
    }

    @Test("View in Shared with no host just asks for the Shared tab")
    func viewSharesWithoutAHost() async {
        let store = makeStore(open: false)

        await store.send(.viewSharesButtonTapped)
        await store.receive(\.delegate.goToSharedTab)
    }

    @Test("View in Shared dismisses an open editor first and leaves the host to close itself")
    func viewSharesWaitsForTheEditor() async {
        var editing = host
        editing.officeEditor = OfficeEditorFeature.State(item: item, serverURL: BrowseTestSupport.serverURL)
        let store = TestStore(initialState: PreviewCoverFeature.State(host: editing)) {
            PreviewCoverFeature()
        }

        await store.send(.viewSharesButtonTapped)
        await store.receive(\.delegate.goToSharedTab)
        await store.receive(\.host.previewDismissed)
        await store.receive(\.host.preview.chromeReset)
        await store.receive(.host(.presented(.officeEditor(.presented(.closeButtonTapped))))) {
            $0.host?.officeEditor?.isClosing = true
        }
        await store.receive(.host(.presented(.officeEditor(.presented(.delegate(.closed))))))
        await store.receive(\.host.previewDismissed) {
            $0.host?.officeEditor = nil
        }
        await store.receive(\.host.preview.dismissed) {
            $0.host?.preview.previewItem = nil
        }
        await store.receive(\.host.preview.delegate.closed)
        await store.receive(\.host.delegate.previewClosed) {
            $0.host = nil
        }
    }

    @Test("A close request drops the host")
    func closeRequestDropsTheHost() async {
        let store = makeStore()

        await store.send(.closeRequested) {
            $0.host = nil
        }
    }

    @Test("The host's transfer requests go up unchanged")
    func transferRequestsGoUp() async {
        let store = makeStore()

        await store.send(.host(.presented(.delegate(.tab(.downloadRequested([item]))))))
        await store.receive(\.delegate.downloadRequested)
        await store.send(.host(.presented(.delegate(.tab(.offlinePinRequested([item]))))))
        await store.receive(\.delegate.offlinePinRequested)
        await store.send(.host(.presented(.delegate(.tab(.offlineUnpinRequested(path: item.id))))))
        await store.receive(\.delegate.offlineUnpinRequested)
        await store.send(.host(.presented(.delegate(.tab(.saveRequested([BrowseFixtures.saveRequest]))))))
        await store.receive(\.delegate.saveRequested)
    }

    @Test("The host's own View in Shared is left to the tab to answer")
    func hostSharesRequestIsLeftToTheTab() async {
        let store = makeStore()

        await store.send(.host(.presented(.delegate(.tab(.goToSharedTab)))))
        await store.receive(\.delegate.hostSharesRequested)
    }

    @Test("The host closing itself drops it")
    func hostClosingDropsIt() async {
        let store = makeStore()

        await store.send(.host(.presented(.delegate(.previewClosed)))) {
            $0.host = nil
        }
    }

    @Test("A rename in the host is reported and keeps it open")
    func renameIsReported() async {
        let store = makeStore()

        await store.send(.host(.presented(.delegate(.renamed))))
        await store.receive(\.delegate.renamed)
    }

    @Test("Removing the file in the host closes it and reports the removal")
    func removalClosesTheHost() async {
        let store = makeStore()

        await store.send(.host(.presented(.delegate(.removed)))) {
            $0.host = nil
        }
        await store.receive(\.delegate.removed)
    }

    @Test("Host delegates the cover does not answer change nothing")
    func otherHostDelegatesChangeNothing() async {
        let store = makeStore()

        await store.send(.host(.presented(.delegate(.openFolder(item)))))
        await store.send(.host(.presented(.delegate(.openPath(path: TestFolder.docs, title: SampleName.documents)))))
        await store.send(.host(.presented(.delegate(.revealInFolder(
            path: TestFolder.docs,
            title: SampleName.documents,
            itemID: item.id
        )))))
        await store.send(.host(.presented(.delegate(.tab(.favoritesChanged)))))
        await store.send(.host(.presented(.delegate(.tab(.uploadRequested([]))))))
        await store.send(.host(.presented(.delegate(.directoryContentsChanged))))
        await store.send(.host(.presented(.delegate(.openDownloadsButtonTapped))))
        await store.send(.host(.presented(.delegate(.openTrashButtonTapped))))
        await store.send(.host(.presented(.delegate(.keptFolderEmptied(removedPaths: [])))))
        await store.send(.host(.presented(.delegate(.contentsChanged(.everything)))))
        await store.send(.host(.presented(.delegate(.listingAnswered(.ok)))))
    }

    @Test("Host actions that are not delegates, a dismissal and a delegate echo change nothing here")
    func otherActionsChangeNothing() async {
        let store = makeStore()

        await store.send(.delegate(.goToSharedTab))
        await store.send(.host(.dismiss)) {
            $0.host = nil
        }
    }
}
