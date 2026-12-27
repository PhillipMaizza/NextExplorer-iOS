import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
@testable import FilesPreview
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

/// Saving text from the editor: a save outlives the preview that started it, a second file can be
/// saved beside a pending one, and a file changed on the server asks before it is overwritten.
@Suite(.isolatedDependencies)
@MainActor
struct BrowseTextEditorTests {
    private let notes = BrowseFixtures.file(SampleName.notesText, in: TestFolder.docs)
    private let other = BrowseFixtures.file("other.txt", in: TestFolder.docs)

    private func afterSave(_ item: FileItem, _ text: String) -> FileItem {
        item.changing(dateModified: MockDate.date, size: Int64(text.utf8.count))
    }

    private func editingState() -> BrowseFeature.State {
        var state = BrowseFixtures.loadedState(TestFolder.docs, items: [notes, other])
        state.preview.previewItem = notes
        state.preview.textContent = TestValue.outdated
        state.preview.textPhase = .loaded
        return state
    }

    private func conflictStore(
        configure: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<BrowseFeature> {
        BrowseFixtures.store(editingState()) {
            $0.filesClient.saveTextContent = { _, _, _ in throw FilesClientError.changedOnServer }
            configure(&$0)
        }
    }

    /// Saves `text` and lets the server answer that the file changed since the editor opened it.
    private func saveIntoAConflict(_ store: TestStoreOf<BrowseFeature>, text: String = TestValue.mine) async {
        await tapSave(store, text) {
            $0.preview.savingTexts[notes.id] = text
        }
        await store.receive(\.preview.textSaveResponse) {
            $0.preview.savingTexts = [:]
            $0.preview.textSaveConflict = BrowsePreviewFeature.State.TextSaveConflict(pendingText: text)
            $0.preview.textSaveError = FilesClientError.changedOnServer.userMessage
        }
    }

    // MARK: Save overlap

    private func receiveDismissal(_ store: TestStoreOf<BrowseFeature>) async {
        await store.receive(\.preview.dismissed) {
            $0.preview.previewItem = nil
            $0.preview.textContent = nil
            $0.preview.textPhase = .idle
        }
        await store.receive(\.preview.delegate.closed)
        await store.receive(.delegate(.previewClosed))
    }

    private func tapSave(
        _ store: TestStoreOf<BrowseFeature>,
        _ text: String,
        expecting update: ((inout BrowseFeature.State) -> Void)? = nil
    ) async {
        await store.send(.preview(.textSaveButtonTapped(text)))
        await store.receive(\.preview.delegate.saveRequested)
        await store.receive(\.preview.textSaveConfirmed, assert: update)
    }

    @Test("A save finishing after the preview closed never writes the editor content")
    func aSaveFinishingAfterThePreviewClosedNeverWritesTheEditorContent() async {
        let gate = AsyncGate()
        let store = BrowseFixtures.store(editingState()) {
            $0.filesClient.saveTextContent = { _, _, text in
                try await gate.wait()
                return text
            }
        }
        await tapSave(store, "new") { $0.preview.savingTexts[notes.id] = "new" }
        #expect(store.state.isSavingTextContent)
        await store.send(.previewDismissed)
        await receiveDismissal(store)
        gate.open()
        await store.receive(\.preview.textSaveResponse) {
            $0.preview.savingTexts = [:]
        }
        await store.receive(\.preview.delegate.saved) {
            $0.items[id: notes.id] = afterSave(notes, "new")
        }
        await store.receive(\.delegate.contentsChanged)
    }

    @Test("A save failing after the preview closed is reported as a toast")
    func aSaveFailingAfterThePreviewClosedIsReportedAsAToast() async {
        let gate = AsyncGate()
        let store = BrowseFixtures.store(editingState()) {
            $0.filesClient.saveTextContent = { _, _, _ in
                try await gate.wait()
                throw FilesClientError.server(statusCode: 500)
            }
        }
        await tapSave(store, "new") {
            $0.preview.savingTexts[notes.id] = "new"
        }
        await store.send(.previewDismissed)
        await receiveDismissal(store)
        gate.open()
        await store.receive(\.preview.textSaveResponse) {
            $0.preview.savingTexts = [:]
        }
        await store.receive(\.preview.delegate.saveFailed) {
            $0.fileActionErrorMessage = FilesClientError.server(statusCode: 500).userMessage
            $0.toast.raise(.warning(FilesClientError.server(statusCode: 500).userMessage))
        }
    }

    @Test(
        "A second save of the same file is ignored while the first is still in flight, even after the preview was reopened"
    )
    func aSecondSaveIsIgnoredWhileTheFirstIsStillInFlight() async {
        let gate = AsyncGate()
        let saves = LockIsolated<[String]>([])
        let store = BrowseFixtures.store(editingState()) {
            $0.filesClient.saveTextContent = { _, _, text in
                saves.withValue { $0.append(text.content) }
                try await gate.wait()
                return text
            }
            $0.filesClient.fetchTextContent = { _, _ in EditorText("on the server") }
        }

        await tapSave(store, "one") { $0.preview.savingTexts[notes.id] = "one" }
        await tapSave(store, "two")
        await store.send(.previewDismissed)
        await receiveDismissal(store)
        await store.send(.rowButtonTapped(notes))
        await store.receive(\.preview.opened) {
            $0.preview.previewItem = notes
            $0.preview.textPhase = .loading
        }
        await store.receive(\.preview.textContentResponse.success) {
            $0.preview.textPhase = .loaded
            $0.preview.textContent = "on the server"
        }
        await tapSave(store, "three")
        gate.open()
        await store.receive(\.preview.textSaveResponse) {
            $0.preview.previewItem = afterSave(notes, "one")
            $0.preview.savingTexts = [:]
            $0.preview.textContent = "one"
            $0.preview.textPreview.notice = .saved
        }
        await store.receive(\.preview.delegate.saved) {
            $0.items[id: notes.id] = afterSave(notes, "one")
        }
        await store.receive(\.delegate.contentsChanged)
        #expect(saves.value == ["one"])
    }

    func installGatedNotesSave(_ deps: inout DependencyValues, saved: LockIsolated<[String]>, gate: AsyncGate) {
        let notesID = notes.id
        deps.filesClient.saveTextContent = { _, path, text in
            saved.withValue { $0.append(path) }
            if path == notesID {
                try await gate.wait()
            }
            return text
        }
        deps.filesClient.fetchTextContent = { _, _ in EditorText(TestValue.other) }
    }

    @Test("A second file can be saved while the first save is still answering")
    func aSecondFileCanBeSavedWhileTheFirstSaveIsStillAnswering() async {
        let gate = AsyncGate()
        let saved = LockIsolated<[String]>([])
        let store = BrowseFixtures.store(editingState()) {
            installGatedNotesSave(&$0, saved: saved, gate: gate)
        }
        await tapSave(store, "one") { $0.preview.savingTexts[notes.id] = "one" }
        await store.send(.previewDismissed)
        await receiveDismissal(store)
        await store.send(.rowButtonTapped(other))
        await store.receive(\.preview.opened) {
            $0.preview.previewItem = other
            $0.preview.textPhase = .loading
        }
        await store.receive(\.preview.textContentResponse.success) {
            $0.preview.textPhase = .loaded
            $0.preview.textContent = TestValue.other
        }
        await tapSave(store, "two") { $0.preview.savingTexts[other.id] = "two" }
        #expect(store.state.isSavingTextContent)
        await store.receive(\.preview.textSaveResponse) {
            $0.preview.previewItem = afterSave(other, "two")
            $0.preview.savingTexts[other.id] = nil
            $0.preview.textContent = "two"
            $0.preview.textPreview.notice = .saved
        }
        await store.receive(\.preview.delegate.saved) {
            $0.items[id: other.id] = afterSave(other, "two")
        }
        await store.receive(\.delegate.contentsChanged)
        gate.open()
        await store.receive(\.preview.textSaveResponse) { $0.preview.savingTexts = [:] }
        await store.receive(\.preview.delegate.saved) { $0.items[id: notes.id] = afterSave(notes, "one") }
        await store.receive(\.delegate.contentsChanged)
        #expect(Set(saved.value) == [TestPath.docsNotes, TestPath.docsOther])
    }

    @Test("Opening another file never cancels the save of the first")
    func openingAnotherFileNeverCancelsTheSaveOfTheFirst() async {
        let gate = AsyncGate()
        let finished = LockIsolated(false)
        let store = BrowseFixtures.store(editingState()) {
            $0.filesClient.saveTextContent = { _, _, text in
                try await gate.wait()
                finished.setValue(true)
                return text
            }
            $0.filesClient.fetchTextContent = { _, _ in EditorText(TestValue.other) }
        }
        await tapSave(store, "one") { $0.preview.savingTexts[notes.id] = "one" }
        await store.send(.rowButtonTapped(other))
        await store.receive(\.preview.opened) {
            $0.preview.previewItem = other
            $0.preview.textContent = nil
            $0.preview.textPhase = .loading
        }
        await store.receive(\.preview.textContentResponse.success) {
            $0.preview.textPhase = .loaded
            $0.preview.textContent = TestValue.other
        }
        gate.open()
        await store.receive(\.preview.textSaveResponse) {
            $0.preview.savingTexts = [:]
        }
        await store.receive(\.preview.delegate.saved) {
            $0.items[id: notes.id] = afterSave(notes, "one")
        }
        await store.receive(\.delegate.contentsChanged)
        #expect(finished.value)
    }

    // MARK: Editor conflicts

    @Test("A file changed on the server prompts instead of saving")
    func aFileChangedOnTheServerPromptsInsteadOfSaving() async {
        let store = conflictStore()

        await saveIntoAConflict(store)
        #expect(store.state.isTextSaveConflictPresented)
    }

    @Test("Overwrite resends the edited text and clears the conflict")
    func overwriteResendsTheEditedTextAndClearsTheConflict() async {
        let attempts = LockIsolated(0)
        let sent = LockIsolated<[String]>([])
        let store = BrowseFixtures.store(editingState()) {
            $0.filesClient.saveTextContent = { _, _, text in
                sent.withValue { $0.append(text.content) }
                let attempt = attempts.withValue { value -> Int in
                    value += 1
                    return value
                }
                if attempt == 1 {
                    throw FilesClientError.changedOnServer
                }
                return text
            }
        }

        await saveIntoAConflict(store)
        await store.send(.preview(.textSaveOverwriteButtonTapped)) {
            $0.preview.textSaveConflict = nil
            $0.preview.textSaveError = nil
            $0.preview.savingTexts[notes.id] = TestValue.mine
        }
        await store.receive(\.preview.textSaveResponse) {
            $0.preview.previewItem = afterSave(notes, TestValue.mine)
            $0.preview.savingTexts = [:]
            $0.preview.textContent = TestValue.mine
            $0.preview.textPreview.notice = .saved
        }
        await store.receive(\.preview.delegate.saved) {
            $0.items[id: notes.id] = afterSave(notes, TestValue.mine)
        }
        await store.receive(\.delegate.contentsChanged)
        #expect(sent.value == [TestValue.mine, TestValue.mine])
    }

    @Test("Cancelling the conflict prompt asks again on the next save without touching the server")
    func cancellingTheConflictPromptAsksAgainOnTheNextSaveWithoutTouchingTheServer() async {
        let attempts = LockIsolated(0)
        let store = conflictStore {
            $0.filesClient.saveTextContent = { _, _, _ in
                attempts.withValue { $0 += 1 }
                throw FilesClientError.changedOnServer
            }
        }

        await saveIntoAConflict(store)
        await store.send(.preview(.textSaveConflictDismissed)) {
            $0.preview.textSaveConflict?.phase = .dismissed
            $0.preview.textSaveError = nil
        }
        await tapSave(store, "mine again") {
            $0.preview.textSaveConflict = BrowsePreviewFeature.State.TextSaveConflict(pendingText: "mine again")
        }
        #expect(attempts.value == 1)
    }

    @Test("Reload fetches the server copy and drops the conflict")
    func reloadFetchesTheServerCopyAndDropsTheConflict() async {
        let store = conflictStore {
            $0.filesClient.fetchTextContent = { _, _ in EditorText("theirs") }
        }

        await saveIntoAConflict(store)
        await store.send(.preview(.textSaveReloadButtonTapped)) {
            $0.preview.textContent = nil
            $0.preview.textSaveError = nil
            $0.preview.textSaveConflict = nil
            $0.preview.textPhase = .loading
        }
        await store.receive(\.preview.textContentResponse.success) {
            $0.preview.textPhase = .loaded
            $0.preview.textContent = "theirs"
        }
    }
}
