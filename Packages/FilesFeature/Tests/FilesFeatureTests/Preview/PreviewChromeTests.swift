import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct PreviewChromeTests {
    private func editingState() -> BrowseFeature.State {
        var state = BrowseFixtures.state(access: BrowseTestSupport.fullAccess)
        state.previewItem = BrowseFixtures.file(SampleName.notesText, size: 10)
        state.textContent = "hello"
        return state
    }

    @Test("Closing with unsaved edits asks first, and cancelling keeps the editor open")
    func closeRequestedAsksThenCancelKeepsEditing() async {
        let store = BrowseFixtures.store(editingState())

        await store.send(.textPreview(.closeRequested)) { $0.textPreview.closeFlow = .confirming }
        await store.send(.textPreview(.closeCancelled)) { $0.textPreview.closeFlow = .idle }
    }

    @Test("Don't Save closes the preview without writing anything")
    func discardAndCloseDismissesThePreview() async {
        var state = editingState()
        state.textPreview.closeFlow = .confirming
        let store = BrowseFixtures.store(state)

        await store.send(.textPreview(.discardAndClose)) { $0.textPreview.closeFlow = .idle }
        await store.receive(.previewDismissed) { $0.previewItem = nil; $0.textContent = nil }
    }

    @Test("Don't Save from the gallery's editor goes back to the gallery")
    func discardAndCloseFromTheGalleryEditorClosesOnlyTheEditor() async {
        var state = editingState()
        state.isPreviewEditing = true
        state.textPreview.closeFlow = .confirming
        let store = BrowseFixtures.store(state)

        await store.send(.textPreview(.discardAndClose)) { $0.textPreview.closeFlow = .idle }
        await store.receive(.previewEditorClosed) { $0.isPreviewEditing = false }
    }

    @Test("Save then close writes the text, shows the saved notice and closes once the save lands")
    func saveAndCloseClosesAfterTheSave() async {
        let store = BrowseFixtures.store(editingState()) {
            $0.filesClient.saveTextContent = { _, _, _ in }
        }

        await store.send(.textPreview(.saveAndClose("hello world"))) { $0.textPreview.closeFlow = .savingThenClosing }
        await store.receive(\.textSaveTapped) { $0.savingTexts = [SampleName.notesText: "hello world"] }
        await store.receive(\.textSaveResponse) {
            $0.savingTexts = [:]
            $0.textContent = "hello world"
            $0.previewItem = $0.previewItem?.changing(
                dateModified: MockDate.date,
                size: Int64("hello world".utf8.count)
            )
            $0.textPreview.closeFlow = .idle
            $0.textPreview.notice = .saved
        }
        await store.receive(.previewDismissed) {
            $0.previewItem = nil
            $0.textContent = nil
            $0.textPreview = TextPreviewState()
        }
    }

    @Test("A failed save while closing keeps the editor open and shows no notice")
    func failedSaveAndCloseStaysOpen() async {
        let store = BrowseFixtures.store(editingState()) {
            $0.filesClient.saveTextContent = { _, _, _ in throw FilesClientError.server(statusCode: 500) }
        }

        await store.send(.textPreview(.saveAndClose("x"))) { $0.textPreview.closeFlow = .savingThenClosing }
        await store.receive(\.textSaveTapped) { $0.savingTexts = [SampleName.notesText: "x"] }
        await store.receive(\.textSaveResponse) {
            $0.savingTexts = [:]
            $0.textSaveError = FilesClientError.server(statusCode: 500).userMessage
            $0.textPreview.closeFlow = .idle
        }
    }

    @Test("The saved notice goes away when dismissed")
    func noticeDismissedHidesIt() async {
        var state = editingState()
        state.textPreview.notice = .saved
        let store = BrowseFixtures.store(state)

        await store.send(.textPreview(.noticeDismissed)) { $0.textPreview.notice = .hidden }
    }

    struct ControlsCase: Sendable, CustomTestStringConvertible {
        let start: GalleryChrome.Controls
        let action: GalleryAction
        let end: GalleryChrome.Controls

        var testDescription: String {
            "\(start) then \(action)"
        }
    }

    @Test(
        "Gallery controls toggle, and starting playback brings them back",
        arguments: [
            ControlsCase(start: .shown, action: .controlsToggled, end: .hidden),
            ControlsCase(start: .hidden, action: .controlsToggled, end: .shown),
            ControlsCase(start: .hidden, action: .controlsRevealed, end: .shown),
            ControlsCase(start: .hidden, action: .playTapped("clip.mp4"), end: .shown),
        ]
    )
    func galleryControls(_ testCase: ControlsCase) async {
        var state = BrowseFixtures.state()
        state.gallery.controls = testCase.start
        let store = BrowseFixtures.store(state)

        await store.send(.gallery(testCase.action)) {
            $0.gallery.controls = testCase.end
            if case let .playTapped(id) = testCase.action {
                $0.gallery.playingItemID = id
            }
        }
    }

    @Test("The gallery starts playing the media file it opened on, and swiping away stops it")
    func galleryAutoplaysTheOpeningMediaFile() async {
        let clip = BrowseFixtures.file(SampleName.clipMP4, size: 10)
        let store = BrowseFixtures.store()

        await store.send(.gallery(.appeared(clip))) { $0.gallery.playingItemID = clip.id }
        await store.send(.gallery(.playbackStopped)) { $0.gallery.playingItemID = nil }
    }

    @Test("A photo opens the gallery without playing anything")
    func galleryDoesNotAutoplayAPhoto() async {
        let store = BrowseFixtures.store()

        await store.send(.gallery(.appeared(BrowseFixtures.file(TestFile.photo, size: 10))))
    }

    @Test("Dismissing the preview resets the gallery")
    func previewDismissedResetsTheGallery() async {
        var state = BrowseFixtures.state()
        let photo = BrowseFixtures.file(TestFile.photo, size: 10)
        state.previewItem = photo
        state.gallery = GalleryChrome(controls: .hidden, playingItemID: photo.id, openedItem: photo)
        let store = BrowseFixtures.store(state)

        await store.send(.previewDismissed) {
            $0.previewItem = nil
            $0.gallery = GalleryChrome()
        }
    }

    @Test("A document's Open button presents it, and closing clears it")
    func itemOpenedPresentsAndClears() async {
        let document = BrowseFixtures.file(SampleName.reportPDF, size: 10)
        let store = BrowseFixtures.store()

        await store.send(.gallery(.itemOpened(document))) { $0.gallery.openedItem = document }
        await store.send(.gallery(.itemOpened(nil))) { $0.gallery.openedItem = nil }
    }

    @Test("A share target set on a preview host is the one its sheet shows")
    func shareTargetChangedSetsTheHostTarget() async {
        let file = BrowseFixtures.file(SampleName.notesText, size: 10)
        let store = BrowseFixtures.store()

        await store.send(.shareTargetChanged(file)) { $0.shareTarget = file }
        await store.send(.shareTargetChanged(nil)) { $0.shareTarget = nil }
    }
}
