import ComposableArchitecture
import CoreModels
@testable import FilesArchive
import FilesClient
@testable import FilesFeature
@testable import FilesPreview
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowsePreviewTests {
    // MARK: Routing a row tap

    @Test("Tapping a folder asks the screen above to open it")
    func rowTappedOnDirectoryEmitsOpenFolderDelegate() async {
        let item = BrowseFixtures.folder(TestFolder.docs)
        let store = BrowseFixtures.store()

        await store.send(.rowButtonTapped(item))
        await store.receive(.delegate(.openFolder(item)))
    }

    struct ViewerCase: Sendable, CustomTestStringConvertible {
        let name: String
        let reason: String

        var testDescription: String {
            "\(name) (\(reason))"
        }
    }

    @Test(
        "A file that needs no fetch only presents its viewer, and nothing is requested",
        arguments: [
            ViewerCase(name: "installer.exe", reason: "a known binary format"),
            ViewerCase(name: "clip.webm", reason: "streamable but not natively playable"),
            ViewerCase(name: "bundle.7z", reason: "an archive the app cannot list"),
            ViewerCase(name: SampleName.clipMP4, reason: "streamable media plays live"),
            ViewerCase(name: TestFile.bundleZip, reason: "a browsable archive lists itself"),
        ]
    )
    func rowTappedOnAFileThatNeedsNoFetchSetsOnlyThePreviewItem(_ viewer: ViewerCase) async {
        let file = BrowseFixtures.file(viewer.name, size: 10)
        // No filesClient override: any preview, download or text fetch fails the test as unimplemented.
        let store = BrowseFixtures.store()

        await store.send(.rowButtonTapped(file))
        await store.receive(\.preview.opened) {
            $0.preview.previewItem = file
            #if os(macOS)
                if viewer.name == TestFile.bundleZip {
                    $0.archiveBrowser = ArchiveBrowserFeature.State(archive: file, serverURL: $0.serverURL)
                }
            #endif
        }
    }

    @Test("A text file shows its viewer at once and fetches the text, without any delegate")
    func rowTappedOnATextFileFetchesItsContentAndEmitsNoDelegate() async {
        let file = BrowseFixtures.file(SampleName.notesText, size: 10)
        let store = BrowseFixtures.store {
            $0.filesClient.fetchTextContent = { _, _ in EditorText(TestValue.helloWorld) }
        }

        await store.send(.rowButtonTapped(file))
        await store.receive(\.preview.opened) {
            $0.preview.previewItem = file
            $0.preview.textPhase = .loading
        }
        await store.receive(\.preview.textContentResponse.success) {
            $0.preview.textPhase = .loaded
            $0.preview.textContent = TestValue.helloWorld
        }
    }

    @Test("A text file that fails to fetch shows a readable message")
    func rowTappedOnATextFileFailingToFetchSurfacesAReadableErrorMessage() async {
        let file = BrowseFixtures.file(SampleName.notesText, size: 10)
        let store = BrowseFixtures.store {
            $0.filesClient.fetchTextContent = { _, _ in throw FilesClientError.server(statusCode: 500) }
        }

        await store.send(.rowButtonTapped(file))
        await store.receive(\.preview.opened) {
            $0.preview.previewItem = file
            $0.preview.textPhase = .loading
        }
        await store.receive(\.preview.textContentResponse.failure) {
            $0.preview.textPhase = .failed(FilesClientError.server(statusCode: 500).userMessage)
        }
    }

    struct DownloadCase: Sendable, CustomTestStringConvertible {
        let name: String
        let endpoint: String
        let fileURL: URL

        var testDescription: String {
            "\(name) via \(endpoint)"
        }
    }

    @Test(
        "A previewable document or an SVG downloads through the preview endpoint, a Word document through the unrestricted download",
        arguments: [
            DownloadCase(
                name: SampleName.reportPDF,
                endpoint: "previewFile",
                fileURL: URL(fileURLWithPath: "/tmp/report.pdf")
            ),
            DownloadCase(name: "logo.svg", endpoint: "previewFile", fileURL: URL(fileURLWithPath: "/tmp/logo.svg")),
            DownloadCase(
                name: TestFile.reportWord,
                endpoint: "downloadRawFile",
                fileURL: URL(fileURLWithPath: "/tmp/report.docx")
            ),
        ]
    )
    func rowTappedOnADownloadedPreviewFetchesThroughTheRightEndpoint(_ download: DownloadCase) async {
        let file = BrowseFixtures.file(download.name, size: 10)
        let calls = LockIsolated<[String]>([])
        let store = BrowseFixtures.store {
            $0.filesClient.previewFile = { _, item in
                calls.withValue { $0.append("previewFile \(item.name)") }
                return download.fileURL
            }
            $0.filesClient.downloadRawFile = { _, item in
                calls.withValue { $0.append("downloadRawFile \(item.name)") }
                return download.fileURL
            }
        }

        await store.send(.rowButtonTapped(file))
        await store.receive(\.preview.opened) {
            $0.preview.previewItem = file
            $0.preview.previewPhase = .loading
        }
        await store.receive(\.preview.previewFileResponse.success) {
            $0.preview.previewPhase = .loaded
            $0.preview.previewFileURL = download.fileURL
        }
        #expect(calls.value == ["\(download.endpoint) \(download.name)"])
    }

    @Test("A failed preview download shows a readable message")
    func aFailedPreviewDownloadSurfacesAReadableErrorMessage() async {
        let file = BrowseFixtures.file(SampleName.reportPDF, size: 10)
        let store = BrowseFixtures.store {
            $0.filesClient.previewFile = { _, _ in throw FilesClientError.server(statusCode: 415) }
        }

        await store.send(.rowButtonTapped(file))
        await store.receive(\.preview.opened) {
            $0.preview.previewItem = file
            $0.preview.previewPhase = .loading
        }
        await store.receive(\.preview.previewFileResponse.failure) {
            $0.preview.previewPhase = .failed(FilesClientError.server(statusCode: 415).userMessage)
        }
    }

    @Test("Dismissing the preview clears every part of its state")
    func previewDismissedClearsAllPreviewState() async {
        var state = BrowseFixtures.state()
        state.preview.previewItem = BrowseFixtures.file(SampleName.notesText, size: 10)
        state.preview.previewFileURL = URL(fileURLWithPath: "/tmp/notes.txt")
        state.preview.previewPhase = .failed("some error")
        let store = BrowseFixtures.store(state)

        await store.send(.previewDismissed)
        await store.receive(\.preview.dismissed) {
            $0.preview.previewItem = nil
            $0.preview.previewFileURL = nil
            $0.preview.previewPhase = .idle
        }
        await store.receive(\.preview.delegate.closed)
        await store.receive(.delegate(.previewClosed))
    }

    // MARK: Google Drive stubs and the browser

    @Test("A Google Drive stub opens its link instead of showing a preview")
    func rowTappedOnAGoogleDriveStubOpensItsLinkInsteadOfPreviewing() async {
        let stub = BrowseFixtures.file("Budget.gsheet", size: 120)
        let opened = LockIsolated<[URL]>([])
        let store = BrowseFixtures.store {
            $0.filesClient.fetchTextContent = { _, _ in try EditorText(FilesFeatureFixture.googleDriveStub.string()) }
            $0.openURL = .init { url in
                opened.withValue { $0.append(url) }
                return true
            }
        }

        await store.send(.rowButtonTapped(stub))
        await store.receive(\.preview.googleDocsPointerButtonTapped)
        await store.receive(\.preview.googleDocsPointerResponse)
        await store.finish()

        #expect(opened.value.map(\.absoluteString) == [TestHost.googleSheet])
    }

    @Test("A Google Drive stub with no readable link falls back to the text viewer and opens nothing")
    func rowTappedOnAnUnreadableGoogleDriveStubFallsBackToTheTextViewer() async {
        let stub = BrowseFixtures.file("broken.gdoc", size: 5)
        let store = BrowseFixtures.store {
            $0.filesClient.fetchTextContent = { _, _ in EditorText(TestFailure.notJSON) }
            $0.openURL = .init { url in
                Issue.record("Opened \(url) for a stub without a link")
                return false
            }
        }

        await store.send(.rowButtonTapped(stub))
        await store.receive(\.preview.googleDocsPointerButtonTapped)
        await store.receive(\.preview.googleDocsPointerResponse) {
            $0.preview.previewItem = stub
            $0.preview.textPhase = .loading
        }
        await store.receive(\.preview.textContentResponse.success) {
            $0.preview.textPhase = .loaded
            $0.preview.textContent = TestFailure.notJSON
        }
    }

    @Test("Open in Safari hands the raw file URL of an HTML page to the system")
    func openInBrowserHandsTheRawFileURLToSafari() async {
        let page = BrowseFixtures.file(TestFile.indexHTML, in: "site", size: 40)
        let opened = LockIsolated<[URL]>([])
        let store = BrowseFixtures.store(BrowseFixtures.state("site")) {
            $0.openURL = .init { url in
                opened.withValue { $0.append(url) }
                return true
            }
        }

        await store.send(.preview(.openInBrowserButtonTapped(page)))
        await store.finish()

        #expect(opened.value == [URL(string: "\(TestHost.exampleURLString)/api/raw?path=site%2Findex.html")])
    }

    @Test("Open in Safari ignores a file that is not HTML")
    func openInBrowserIsIgnoredForNonHTMLFiles() async {
        let store = BrowseFixtures.store {
            $0.openURL = .init { url in
                Issue.record("Opened \(url) for a text file")
                return false
            }
        }

        await store.send(.preview(.openInBrowserButtonTapped(BrowseFixtures.file(SampleName.notesText, size: 4))))
    }

    // MARK: Saving text

    @Test("Saving text sends it to the server and shows it as the new content")
    func textSaveTappedSavesContentAndUpdatesState() async {
        var state = BrowseFixtures.state(access: BrowseTestSupport.fullAccess)
        state.preview.previewItem = BrowseFixtures.file(SampleName.notesText, size: 10)
        state.preview.textContent = TestValue.hello
        let saved = LockIsolated<[String]>([])
        let store = BrowseFixtures.store(state) {
            $0.filesClient.saveTextContent = { _, path, text in
                saved.withValue { $0.append("\(path): \(text.content)") }
                return text
            }
        }

        await store.send(.preview(.textSaveButtonTapped(TestValue.helloWorld)))
        await store.receive(\.preview.delegate.saveRequested)
        await store.receive(\.preview.textSaveConfirmed) {
            $0.preview.savingTexts = [SampleName.notesText: TestValue.helloWorld]
        }
        await store.receive(\.preview.textSaveResponse) {
            $0.preview.savingTexts = [:]
            $0.preview.textContent = TestValue.helloWorld
            $0.preview.previewItem = BrowseFixtures.file(SampleName.notesText, size: 10)
                .changing(dateModified: MockDate.date, size: Int64(TestValue.helloWorld.utf8.count))
            $0.preview.textPreview.notice = .saved
        }
        await store.receive(\.preview.delegate.saved)
        await store.receive(\.delegate.contentsChanged)
        #expect(saved.value == ["notes.txt: hello world"])
    }

    @Test("Saving text where the server refuses writes sends nothing")
    func savingTextWithoutWriteAccessSendsNothing() async {
        var state = BrowseFixtures.state(access: BrowseTestSupport.readOnlyAccess)
        state.preview.previewItem = BrowseFixtures.file(SampleName.notesText, size: 10)
        state.preview.textContent = TestValue.hello
        let store = BrowseFixtures.store(state)

        await store.send(.preview(.textSaveButtonTapped("changed")))
        await store.receive(\.preview.delegate.saveRequested)
    }

    @Test("A failed save shows a readable message and keeps the old content")
    func textSaveTappedFailureSurfacesAReadableErrorMessage() async {
        var state = BrowseFixtures.state(access: BrowseTestSupport.fullAccess)
        state.preview.previewItem = BrowseFixtures.file(SampleName.notesText, size: 10)
        state.preview.textContent = TestValue.hello
        let store = BrowseFixtures.store(state) {
            $0.filesClient.saveTextContent = { _, _, _ in throw FilesClientError.server(statusCode: 500) }
        }

        await store.send(.preview(.textSaveButtonTapped(TestValue.helloWorld)))
        await store.receive(\.preview.delegate.saveRequested)
        await store.receive(\.preview.textSaveConfirmed) {
            $0.preview.savingTexts = [SampleName.notesText: TestValue.helloWorld]
        }
        await store.receive(\.preview.textSaveResponse) {
            $0.preview.savingTexts = [:]
            $0.preview.textSaveError = FilesClientError.server(statusCode: 500).userMessage
        }
    }

    @Test("Saving with no file open does nothing")
    func textSaveTappedWithNoPreviewItemDoesNothing() async {
        let store = BrowseFixtures.store()

        await store.send(.preview(.textSaveButtonTapped("orphaned content")))
    }

    // MARK: Actions that close the preview first

    struct Handoff: Sendable, CustomTestStringConvertible {
        let action: BrowseFeature.Action
        let delegate: BrowseFeature.Action.Delegate

        var testDescription: String {
            "\(delegate)"
        }
    }

    @Test(
        "An action taken from the preview closes the cover first, then reaches the tab after the settle delay",
        arguments: [
            Handoff(action: .previewDownloadsToastButtonTapped, delegate: .openDownloadsButtonTapped),
            Handoff(action: .goToSharedTabFromPreview, delegate: .tab(.goToSharedTab)),
        ]
    )
    func anActionFromThePreviewDismissesTheCoverThenSwitchesTabsAfterASettle(_ handoff: Handoff) async {
        var state = BrowseFixtures.state()
        state.preview.previewItem = BrowseFixtures.file("archive.bin")
        let clock = TestClock()
        let store = BrowseFixtures.store(state) { $0.continuousClock = clock }

        await store.send(handoff.action)
        await store.receive(.previewDismissed)
        await store.receive(\.preview.dismissed) {
            $0.preview.previewItem = nil
        }
        await store.receive(\.preview.delegate.closed)
        await store.receive(.delegate(.previewClosed))
        await clock.advance(by: .milliseconds(349))
        await store.send(.scrollTargetShown)
        await clock.advance(by: .milliseconds(1))
        await store.receive(.delegate(handoff.delegate))
    }
}
