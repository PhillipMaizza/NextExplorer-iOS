import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesPreview
import FilesSupport
import FilesSupportTestSupport
import Foundation
import SwiftUI
import Testing
import TestUtils

private enum Constants {
    static let file = URL(fileURLWithPath: TestPath.cachedReportPDF)
    static let link = TestHost.googleSheet
}

extension BrowsePreviewFeatureTests {
    private var report: FileItem {
        BrowseFixtures.file(SampleName.reportPDF, in: TestFolder.docs)
    }

    private func empty() -> BrowsePreviewFeature.State {
        BrowsePreviewFeature.State(serverURL: BrowseTestSupport.serverURL, directoryPath: TestFolder.docs)
    }

    @Test("Opening a document downloads it, and reload downloads it again")
    func openingADocumentDownloadsIt() async {
        let store = TestStore(initialState: empty()) {
            BrowsePreviewFeature()
        } withDependencies: {
            $0.filesClient.previewFile = { _, _ in Constants.file }
        }

        await store.send(.opened(report)) {
            $0.previewItem = report
            $0.previewPhase = .loading
        }
        await store.receive(\.previewFileResponse) {
            $0.previewPhase = .loaded
            $0.previewFileURL = Constants.file
        }
        await store.send(.reloadRequested) {
            $0.previewFileURL = nil
            $0.previewPhase = .loading
        }
        await store.receive(\.previewFileResponse) {
            $0.previewPhase = .loaded
            $0.previewFileURL = Constants.file
        }
    }

    @Test("A failed download shows why")
    func aFailedDownloadShowsWhy() async {
        let store = TestStore(initialState: empty()) { BrowsePreviewFeature() }

        await store.send(.previewFileResponse(.failure(.offline))) {
            $0.previewPhase = .failed(FilesClientError.offline.userMessage)
        }
    }

    @Test("Edit from the gallery reads the text fresh and closing the editor keeps it")
    func editingFromTheGallery() async {
        var initial = previewing()
        initial.gallery.controls = .hidden
        let store = TestStore(initialState: initial) {
            BrowsePreviewFeature()
        } withDependencies: {
            $0.filesClient.fetchTextContent = { _, _ in EditorText(TestValue.hello) }
        }

        await store.send(.previewEditButtonTapped(notes)) {
            $0.previewTraits = .editing
            $0.textContent = nil
            $0.textPhase = .loading
            $0.gallery = GalleryChrome()
        }
        await store.receive(\.textContentResponse) {
            $0.textContent = TestValue.hello
            $0.textPhase = .loaded
        }
        await store.send(.previewEditorClosed) {
            $0.previewTraits = []
        }
    }

    @Test("Preview without the editor opens the file for reading")
    func previewWithoutTheEditor() async {
        var initial = empty()
        initial.previewTraits = .editing
        let store = TestStore(initialState: initial) {
            BrowsePreviewFeature()
        } withDependencies: {
            $0.filesClient.fetchTextContent = { _, _ in EditorText(TestValue.hello) }
        }

        await store.send(.previewWithoutEditorButtonTapped(notes)) {
            $0.previewItem = notes
            $0.previewTraits = []
            $0.textPhase = .loading
        }
        await store.receive(\.textContentResponse) {
            $0.textContent = TestValue.hello
            $0.textPhase = .loaded
        }
    }

    @Test("What the screen reports about the open file is recorded without any effect")
    func screenReportsAreRecorded() async {
        let renamed = BrowseFixtures.file(TestFile.aText, in: TestFolder.docs)
        var initial = empty()
        initial.gallery.controls = .hidden
        let store = TestStore(initialState: initial) { BrowsePreviewFeature() }

        await store.send(.shownInOfficeEditor(report)) { $0.previewItem = report }
        await store.send(.itemRenamed(from: report.id, to: renamed)) { $0.previewItem = renamed }
        await store.send(.fileCreated(renamed.id)) { $0.newlyCreatedFileID = renamed.id }
        await store.send(.outsideListingMarked) { $0.previewTraits = .outsideListing }
        await store.send(.chromeReset) { $0.gallery = GalleryChrome() }
    }

    @Test("Open in Browser opens an HTML file's address")
    func openInBrowserOpensTheAddress() async {
        let page = BrowseFixtures.file(TestFile.indexHTML, in: TestFolder.docs)
        let opened = LockIsolated<[URL]>([])
        let store = TestStore(initialState: empty()) {
            BrowsePreviewFeature()
        } withDependencies: {
            $0.openURL = OpenURLEffect { url in
                opened.withValue { $0.append(url) }
                return true
            }
        }

        await store.send(.openInBrowserButtonTapped(page))

        await store.finish()
        #expect(opened.value == [FilesClient.rawFileURL(serverURL: BrowseTestSupport.serverURL, item: page)])
    }

    @Test("A Google Drive stub opens its link")
    func aGoogleStubOpensItsLink() async throws {
        let stub = try String(decoding: JSONEncoder().encode(["url": Constants.link]), as: UTF8.self)
        let opened = LockIsolated<[URL]>([])
        let store = TestStore(initialState: empty()) {
            BrowsePreviewFeature()
        } withDependencies: {
            $0.filesClient.fetchTextContent = { _, _ in EditorText(stub) }
            $0.openURL = OpenURLEffect { url in
                opened.withValue { $0.append(url) }
                return true
            }
        }

        await store.send(.googleDocsPointerButtonTapped(notes))
        await store.receive(\.googleDocsPointerResponse)

        await store.finish()
        #expect(try opened.value == [#require(URL(string: Constants.link))])
    }

    @Test("A stub that cannot be read falls back to the text viewer")
    func anUnreadableStubShowsAsText() async {
        let store = TestStore(initialState: empty()) {
            BrowsePreviewFeature()
        } withDependencies: {
            $0.filesClient.fetchTextContent = { _, _ in throw FilesClientError.offline }
        }

        await store.send(.googleDocsPointerResponse(item: notes, .failure(.offline))) {
            $0.previewItem = notes
            $0.textPhase = .loading
        }
        await store.receive(\.textContentResponse.failure) {
            $0.textPhase = .failed(FilesClientError.offline.userMessage)
        }
    }

    @Test("A save is checked against the version its editor opened, then against the one it saved")
    func aSaveSendsTheVersionItsEditorHolds() async {
        let sent = LockIsolated<[String?]>([])
        let store = TestStore(initialState: previewing()) { BrowsePreviewFeature() } withDependencies: {
            $0.date = .constant(MockDate.date)
            $0.filesClient.saveTextContent = { _, _, text in
                sent.withValue { $0.append(text.etag) }
                return EditorText(text.content, etag: TestETag.second)
            }
        }

        await store.send(.textContentResponse(.success(EditorText(TestValue.fresh, etag: TestETag.first)))) {
            $0.textContent = TestValue.fresh
            $0.textETag = TestETag.first
        }
        for text in [TestValue.helloWorld, TestValue.hello] {
            await store.send(.textSaveConfirmed(text)) { $0.savingTexts = [notes.id: text] }
            await store.receive(\.textSaveResponse) {
                $0.savingTexts = [:]
                $0.textContent = text
                $0.textETag = TestETag.second
                $0.previewItem = notes.changing(dateModified: MockDate.date, size: Int64(text.utf8.count))
                $0.textPreview.notice = .saved
            }
            await store.receive(\.delegate.saved)
        }

        #expect(sent.value == [TestETag.first, TestETag.second])
    }

    @Test("Overwriting a conflict or renaming the open file saves without a version check", arguments: [false, true])
    func aSaveWithNothingToCompareIsUnchecked(isRenamed: Bool) async {
        let sent = LockIsolated<[String?]>([])
        var initial = previewing()
        initial.textETag = TestETag.first
        initial.textSaveConflict = isRenamed ? nil : .init(pendingText: TestValue.helloWorld)
        let store = TestStore(initialState: initial) { BrowsePreviewFeature() } withDependencies: {
            $0.date = .constant(MockDate.date)
            $0.filesClient.saveTextContent = { _, _, text in
                sent.withValue { $0.append(text.etag) }
                return text
            }
        }

        var open = notes
        if isRenamed {
            open = BrowseFixtures.file(TestFile.aText, in: TestFolder.docs)
            await store.send(.itemRenamed(from: notes.id, to: open)) {
                $0.previewItem = open
                $0.textETag = nil
            }
            await store.send(.textSaveConfirmed(TestValue.helloWorld)) {
                $0.savingTexts = [open.id: TestValue.helloWorld]
            }
        } else {
            await store.send(.textSaveOverwriteButtonTapped) {
                $0.textSaveConflict = nil
                $0.textETag = nil
                $0.savingTexts = [open.id: TestValue.helloWorld]
            }
        }
        await store.receive(\.textSaveResponse) {
            $0.savingTexts = [:]
            $0.textContent = TestValue.helloWorld
            $0.previewItem = open.changing(dateModified: MockDate.date, size: Int64(TestValue.helloWorld.utf8.count))
            $0.textPreview.notice = .saved
        }
        await store.receive(\.delegate.saved)

        #expect(sent.value == [nil])
    }

    @Test("A save conflict can be dismissed, overwritten or replaced by the server's text")
    func saveConflictChoices() async {
        var initial = previewing()
        initial.textSaveConflict = .init(pendingText: TestValue.helloWorld)
        initial.textSaveError = FilesClientError.changedOnServer.userMessage
        let store = TestStore(initialState: initial) {
            BrowsePreviewFeature()
        } withDependencies: {
            $0.date = .constant(MockDate.date)
            $0.filesClient.saveTextContent = { _, _, text in text }
            $0.filesClient.fetchTextContent = { _, _ in EditorText(TestValue.hello) }
        }

        await store.send(.textSaveConflictDismissed) {
            $0.textSaveConflict?.phase = .dismissed
            $0.textSaveError = nil
        }
        await store.send(.textSaveOverwriteButtonTapped) {
            $0.textSaveConflict = nil
            $0.savingTexts = [notes.id: TestValue.helloWorld]
        }
        await store.receive(\.textSaveResponse) {
            $0.savingTexts = [:]
            $0.previewItem = notes.changing(dateModified: MockDate.date, size: Int64(TestValue.helloWorld.utf8.count))
            $0.textPreview.notice = .saved
        }
        await store.receive(\.delegate.saved)
        await store.send(.textSaveReloadButtonTapped) {
            $0.textContent = nil
            $0.textPhase = .loading
        }
        await store.receive(\.textContentResponse) {
            $0.textContent = TestValue.hello
            $0.textPhase = .loaded
        }
    }
}
