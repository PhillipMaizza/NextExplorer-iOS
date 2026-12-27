import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
@testable import FilesPreview
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseOfficeEditorTests {
    private let letter = BrowseFixtures.file(TestFile.letter, size: 4096)
    private let downloaded = URL(fileURLWithPath: "/tmp/letter.docx")

    private func state(officeExtensions: [String], opensInEditor: Bool = true) -> BrowseFeature.State {
        var state = BrowseFixtures.loadedState(items: [letter])
        state.officeExtensions = officeExtensions
        state.$shouldOpenOfficeInEditor.withLock { $0 = opensInEditor }
        return state
    }

    @Test("An office file the server's editor opens goes straight into the editor")
    func officeFileOpensEditor() async {
        let store = BrowseFixtures.store(state(officeExtensions: TestKind.officeEditorTypes))

        await store.send(.rowButtonTapped(letter)) {
            $0.officeEditor = OfficeEditorFeature.State(item: letter, serverURL: BrowseTestSupport.serverURL)
        }
        await store.receive(\.preview.shownInOfficeEditor) {
            $0.preview.previewItem = letter
        }
        #expect(store.state.isPreviewContentReady)
    }

    @Test(
        "Without the editor on the server, or with it switched off in Settings, an office file previews",
        arguments: [
            (officeExtensions: [String](), opensInEditor: true),
            (officeExtensions: TestKind.officeEditorTypes, opensInEditor: false),
            (officeExtensions: [String](), opensInEditor: false),
        ]
    )
    func noEditorPreviews(officeExtensions: [String], opensInEditor: Bool) async {
        let downloaded = downloaded
        let store = BrowseFixtures.store(state(officeExtensions: officeExtensions, opensInEditor: opensInEditor)) {
            $0.filesClient.downloadRawFile = { _, _ in downloaded }
        }

        await store.send(.rowButtonTapped(letter))
        await store.receive(\.preview.opened) {
            $0.preview.previewItem = letter
            $0.preview.previewPhase = .loading
        }
        await store.receive(\.preview.previewFileResponse.success) {
            $0.preview.previewPhase = .loaded
            $0.preview.previewFileURL = downloaded
        }
    }

    @Test("A PDF keeps its own viewer even when the server's editor lists it")
    func pdfKeepsViewer() async {
        let report = BrowseFixtures.file(SampleName.reportPDF, size: 10)
        let downloaded = downloaded
        var initial = state(officeExtensions: TestKind.officeEditorTypes)
        initial.items.append(report)
        let store = BrowseFixtures.store(initial) {
            $0.filesClient.previewFile = { _, _ in downloaded }
        }

        await store.send(.rowButtonTapped(report))
        await store.receive(\.preview.opened) {
            $0.preview.previewItem = report
            $0.preview.previewPhase = .loading
        }
        await store.receive(\.preview.previewFileResponse.success) {
            $0.preview.previewPhase = .loaded
            $0.preview.previewFileURL = downloaded
        }
    }

    @Test("Closing the editor closes the preview")
    func editorClosedDismisses() async {
        var initial = state(officeExtensions: TestKind.officeEditorTypes)
        initial.preview.previewItem = letter
        initial.officeEditor = OfficeEditorFeature.State(item: letter, serverURL: BrowseTestSupport.serverURL)
        initial.officeEditor?.isClosing = true
        let store = BrowseFixtures.store(initial)

        await store.send(.officeEditor(.presented(.delegate(.closed))))
        await store.receive(\.previewDismissed) {
            $0.officeEditor = nil
        }
        await store.receive(\.preview.dismissed) {
            $0.preview.previewItem = nil
        }
        await store.receive(\.preview.delegate.closed)
        await store.receive(.delegate(.previewClosed))
    }

    @Test("Closing after editing reloads the folder so the row shows the saved file")
    func closeAfterEditingReloads() async {
        let favorites = AsyncGate()
        var initial = state(officeExtensions: TestKind.officeEditorTypes)
        initial.preview.previewItem = letter
        var editor = OfficeEditorFeature.State(item: letter, serverURL: BrowseTestSupport.serverURL)
        editor.launch = OfficeLaunch(
            documentServerURL: BrowseTestSupport.serverURL,
            config: Data(),
            sessionID: Constants.session
        )
        editor.isClosing = true
        initial.officeEditor = editor
        let store = BrowseFixtures.store(initial) {
            $0.serveEmptyFolders()
            $0.filesClient.browse = { _, _ in throw FilesClientError.server(statusCode: 502) }
            $0.holdFavorites(favorites)
        }

        await store.send(.officeEditor(.presented(.delegate(.closed)))) {
            $0.phase = .loading
        }
        await store.receive(\.previewDismissed) { $0.officeEditor = nil }
        await store.receive(\.preview.dismissed) { $0.preview.previewItem = nil }
        await store.receive(\.preview.delegate.closed)
        await store.receive(.delegate(.previewClosed))
        await store.receive(\.itemsResponse.failure) {
            $0.listingFailure = .serverProblem(statusCode: 502)
        }
        await store.receive(.delegate(.listingAnswered(.ok)))
        await store.receive(\.offlineListingResolved) {
            $0.phase = .loaded
            $0.access = $0.access.map { BrowseFeature.shownAccess($0, isNarrowed: true) }
            $0.dataSource = .cached(fetchedAt: MockDate.date)
        }
        await store.receive(\.offline.availabilityRequested)
        await store.receive(\.offline.offlineAvailabilityComputed)
        favorites.open()
        await store.receive(\.favoritesResponse) {
            $0.hasLoadedFavorites = true
        }
    }

    @Test("View in Shared from a Favorites preview closes the editor before the host goes")
    func viewSharesWaitsForEditorClose() async {
        let serverURL = BrowseTestSupport.serverURL
        var host = BrowseFeature.State.previewHost(for: letter, serverURL: serverURL, folderTitle: SampleName.documents)
        host.preview.previewItem = letter
        host.officeEditor = OfficeEditorFeature.State(item: letter, serverURL: serverURL)
        var initial = FavoritesFeature.State(serverURL: serverURL)
        initial.previewCover.host = host
        let store = TestStore(initialState: initial) {
            FavoritesFeature()
        } withDependencies: {
            $0.date = .constant(MockDate.date)
        }

        await store.send(.previewCover(.viewSharesButtonTapped))
        await store.receive(.previewCover(.delegate(.goToSharedTab)))
        await store.receive(.previewCover(.host(.presented(.previewDismissed))))
        await store.receive(.delegate(.tab(.goToSharedTab)))
        await store.receive(.previewCover(.host(.presented(.preview(.chromeReset)))))
        await store.receive(.previewCover(.host(.presented(.officeEditor(.presented(.closeButtonTapped)))))) {
            $0.previewCover.host?.officeEditor?.isClosing = true
        }
        await store.receive(.previewCover(.host(.presented(.officeEditor(.presented(.delegate(.closed)))))))
        await store.receive(.previewCover(.host(.presented(.previewDismissed)))) {
            $0.previewCover.host?.officeEditor = nil
        }
        await store.receive(.previewCover(.host(.presented(.preview(.dismissed))))) {
            $0.previewCover.host?.preview.previewItem = nil
        }
        await store.receive(.previewCover(.host(.presented(.preview(.delegate(.closed))))))
        await store.receive(.previewCover(.host(.presented(.delegate(.previewClosed))))) {
            $0.previewCover.host = nil
        }
    }

    @Test("Any other way of closing the preview runs the editor's close first")
    func dismissWaitsForEditorClose() async {
        var initial = state(officeExtensions: TestKind.officeEditorTypes)
        initial.preview.previewItem = letter
        initial.officeEditor = OfficeEditorFeature.State(item: letter, serverURL: BrowseTestSupport.serverURL)
        let store = BrowseFixtures.store(initial)

        await store.send(.previewDismissed)
        await store.receive(\.preview.chromeReset)
        await store.receive(.officeEditor(.presented(.closeButtonTapped))) {
            $0.officeEditor?.isClosing = true
        }
        await store.receive(.officeEditor(.presented(.delegate(.closed))))
        await store.receive(\.previewDismissed) {
            $0.officeEditor = nil
        }
        await store.receive(\.preview.dismissed) {
            $0.preview.previewItem = nil
        }
        await store.receive(\.preview.delegate.closed)
        await store.receive(.delegate(.previewClosed))
    }

    @Test("A Favorites preview stays up until the editor has closed")
    func hostWaitsForEditorClose() async {
        let serverURL = BrowseTestSupport.serverURL
        var host = BrowseFeature.State.previewHost(for: letter, serverURL: serverURL, folderTitle: SampleName.documents)
        host.preview.previewItem = letter
        host.officeEditor = OfficeEditorFeature.State(item: letter, serverURL: serverURL)
        var initial = FavoritesFeature.State(serverURL: serverURL)
        initial.previewCover.host = host
        let store = TestStore(initialState: initial) {
            FavoritesFeature()
        } withDependencies: {
            $0.date = .constant(MockDate.date)
        }

        await store.send(.previewCover(.host(.presented(.previewDismissed))))
        await store.receive(.previewCover(.host(.presented(.preview(.chromeReset)))))
        await store.receive(.previewCover(.host(.presented(.officeEditor(.presented(.closeButtonTapped)))))) {
            $0.previewCover.host?.officeEditor?.isClosing = true
        }
        await store.receive(.previewCover(.host(.presented(.officeEditor(.presented(.delegate(.closed)))))))
        await store.receive(.previewCover(.host(.presented(.previewDismissed)))) {
            $0.previewCover.host?.officeEditor = nil
        }
        await store.receive(.previewCover(.host(.presented(.preview(.dismissed))))) {
            $0.previewCover.host?.preview.previewItem = nil
        }
        await store.receive(.previewCover(.host(.presented(.preview(.delegate(.closed))))))
        await store.receive(.previewCover(.host(.presented(.delegate(.previewClosed))))) {
            $0.previewCover.host = nil
        }
    }

    @Test("Offline, the editor steps aside for the preview")
    func offlineFallsBackToPreview() async {
        let downloaded = downloaded
        var initial = state(officeExtensions: TestKind.officeEditorTypes)
        initial.preview.previewItem = letter
        initial.officeEditor = OfficeEditorFeature.State(item: letter, serverURL: BrowseTestSupport.serverURL)
        let store = BrowseFixtures.store(initial) {
            $0.filesClient.downloadRawFile = { _, _ in downloaded }
        }

        await store.send(.officeEditor(.presented(.delegate(.unavailableOffline)))) {
            $0.officeEditor = nil
            $0.toast.raise(.warning(L10n.OfficeEditor.offlineCopy))
        }
        await store.receive(\.preview.reloadRequested) {
            $0.preview.previewPhase = .loading
        }
        await store.receive(\.preview.previewFileResponse.success) {
            $0.preview.previewPhase = .loaded
            $0.preview.previewFileURL = downloaded
        }
    }

    @Test("Preview in the menu opens the read only preview, not the editor")
    func previewMenuSkipsEditor() async {
        let downloaded = downloaded
        let store = BrowseFixtures.store(state(officeExtensions: TestKind.officeEditorTypes)) {
            $0.filesClient.downloadRawFile = { _, _ in downloaded }
        }

        await store.send(.preview(.previewWithoutEditorButtonTapped(letter))) {
            $0.preview.previewItem = letter
            $0.preview.previewPhase = .loading
        }
        await store.receive(\.preview.previewFileResponse.success) {
            $0.preview.previewPhase = .loaded
            $0.preview.previewFileURL = downloaded
        }
    }
}

private enum Constants {
    static let session = TestSession.firstID
}
