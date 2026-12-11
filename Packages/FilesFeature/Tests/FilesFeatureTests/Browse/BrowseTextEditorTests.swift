import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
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
        state.previewItem = notes
        state.textContent = TestValue.outdated
        state.textPhase = .loaded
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
        await store.send(.preview(.textSaveTapped(text))) {
            $0.savingTexts[notes.id] = text
        }
        await store.receive(\.preview.textSaveResponse) {
            $0.savingTexts = [:]
            $0.textSaveConflict = BrowseFeature.State.TextSaveConflict(pendingText: text)
            $0.textSaveError = FilesClientError.changedOnServer.userMessage
        }
    }

    // MARK: Save overlap

    @Test("A save finishing after the preview closed never writes the editor content")
    func aSaveFinishingAfterThePreviewClosedNeverWritesTheEditorContent() async {
        let gate = AsyncGate()
        let store = BrowseFixtures.store(editingState()) {
            $0.filesClient.saveTextContent = { _, _, _ in try await gate.wait() }
        }

        await store.send(.preview(.textSaveTapped("new"))) {
            $0.savingTexts[notes.id] = "new"
        }
        #expect(store.state.isSavingTextContent)
        await store.send(.previewDismissed) {
            $0.previewItem = nil
            $0.textContent = nil
            $0.textPhase = .idle
        }
        await store.receive(.delegate(.previewClosed))
        gate.open()
        await store.receive(\.preview.textSaveResponse) {
            $0.savingTexts = [:]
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

        await store.send(.preview(.textSaveTapped("new"))) {
            $0.savingTexts[notes.id] = "new"
        }
        await store.send(.previewDismissed) {
            $0.previewItem = nil
            $0.textContent = nil
            $0.textPhase = .idle
        }
        await store.receive(.delegate(.previewClosed))
        gate.open()
        await store.receive(\.preview.textSaveResponse) {
            $0.savingTexts = [:]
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
            $0.filesClient.saveTextContent = { _, _, content in
                saves.withValue { $0.append(content) }
                try await gate.wait()
            }
            $0.filesClient.fetchTextContent = { _, _ in "on the server" }
        }

        await store.send(.preview(.textSaveTapped("one"))) { $0.savingTexts[notes.id] = "one" }
        await store.send(.preview(.textSaveTapped("two")))
        await store.send(.previewDismissed) {
            $0.previewItem = nil
            $0.textContent = nil
            $0.textPhase = .idle
        }
        await store.receive(.delegate(.previewClosed))
        await store.send(.rowTapped(notes)) {
            $0.previewItem = notes
            $0.textPhase = .loading
        }
        await store.receive(\.preview.textContentResponse.success) {
            $0.textPhase = .loaded
            $0.textContent = "on the server"
        }
        await store.send(.preview(.textSaveTapped("three")))
        gate.open()
        await store.receive(\.preview.textSaveResponse) {
            $0.previewItem = afterSave(notes, "one")
            $0.savingTexts = [:]
            $0.textContent = "one"
            $0.textPreview.notice = .saved
        }
        await store.receive(\.preview.delegate.saved) {
            $0.items[id: notes.id] = afterSave(notes, "one")
        }
        await store.receive(\.delegate.contentsChanged)
        #expect(saves.value == ["one"])
    }

    func installGatedNotesSave(_ deps: inout DependencyValues, saved: LockIsolated<[String]>, gate: AsyncGate) {
        let notesID = notes.id
        deps.filesClient.saveTextContent = { _, path, _ in
            saved.withValue { $0.append(path) }
            if path == notesID {
                try await gate.wait()
            }
        }
        deps.filesClient.fetchTextContent = { _, _ in TestValue.other }
    }

    @Test("A second file can be saved while the first save is still answering")
    func aSecondFileCanBeSavedWhileTheFirstSaveIsStillAnswering() async {
        let gate = AsyncGate()
        let saved = LockIsolated<[String]>([])
        let store = BrowseFixtures.store(editingState()) {
            installGatedNotesSave(&$0, saved: saved, gate: gate)
        }

        await store.send(.preview(.textSaveTapped("one"))) { $0.savingTexts[notes.id] = "one" }
        await store.send(.previewDismissed) {
            $0.previewItem = nil
            $0.textContent = nil
            $0.textPhase = .idle
        }
        await store.receive(.delegate(.previewClosed))
        await store.send(.rowTapped(other)) {
            $0.previewItem = other
            $0.textPhase = .loading
        }
        await store.receive(\.preview.textContentResponse.success) {
            $0.textPhase = .loaded
            $0.textContent = TestValue.other
        }
        await store.send(.preview(.textSaveTapped("two"))) { $0.savingTexts[other.id] = "two" }
        #expect(store.state.isSavingTextContent)
        await store.receive(\.preview.textSaveResponse) {
            $0.previewItem = afterSave(other, "two")
            $0.savingTexts[other.id] = nil
            $0.textContent = "two"
            $0.textPreview.notice = .saved
        }
        await store.receive(\.preview.delegate.saved) {
            $0.items[id: other.id] = afterSave(other, "two")
        }
        await store.receive(\.delegate.contentsChanged)
        gate.open()
        await store.receive(\.preview.textSaveResponse) { $0.savingTexts = [:] }
        await store.receive(\.preview.delegate.saved) { $0.items[id: notes.id] = afterSave(notes, "one") }
        await store.receive(\.delegate.contentsChanged)
        #expect(Set(saved.value) == [TestPath.docsNotes, "Docs/other.txt"])
    }

    @Test("Opening another file never cancels the save of the first")
    func openingAnotherFileNeverCancelsTheSaveOfTheFirst() async {
        let gate = AsyncGate()
        let finished = LockIsolated(false)
        let store = BrowseFixtures.store(editingState()) {
            $0.filesClient.saveTextContent = { _, _, _ in
                try await gate.wait()
                finished.setValue(true)
            }
            $0.filesClient.fetchTextContent = { _, _ in TestValue.other }
        }

        await store.send(.preview(.textSaveTapped("one"))) { $0.savingTexts[notes.id] = "one" }
        await store.send(.rowTapped(other)) {
            $0.previewItem = other
            $0.textContent = nil
            $0.textPhase = .loading
        }
        await store.receive(\.preview.textContentResponse.success) {
            $0.textPhase = .loaded
            $0.textContent = TestValue.other
        }
        gate.open()
        await store.receive(\.preview.textSaveResponse) {
            $0.savingTexts = [:]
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
            $0.filesClient.saveTextContent = { _, _, content in
                sent.withValue { $0.append(content) }
                let attempt = attempts.withValue { value -> Int in
                    value += 1
                    return value
                }
                if attempt == 1 {
                    throw FilesClientError.changedOnServer
                }
            }
        }

        await saveIntoAConflict(store)
        await store.send(.preview(.textSaveOverwriteTapped)) {
            $0.textSaveConflict = nil
            $0.textSaveError = nil
            $0.savingTexts[notes.id] = TestValue.mine
        }
        await store.receive(\.preview.textSaveResponse) {
            $0.previewItem = afterSave(notes, TestValue.mine)
            $0.savingTexts = [:]
            $0.textContent = TestValue.mine
            $0.textPreview.notice = .saved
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
            $0.textSaveConflict?.phase = .dismissed
            $0.textSaveError = nil
        }
        await store.send(.preview(.textSaveTapped("mine again"))) {
            $0.textSaveConflict = BrowseFeature.State.TextSaveConflict(pendingText: "mine again")
        }
        #expect(attempts.value == 1)
    }

    @Test("Reload fetches the server copy and drops the conflict")
    func reloadFetchesTheServerCopyAndDropsTheConflict() async {
        let store = conflictStore {
            $0.filesClient.fetchTextContent = { _, _ in "theirs" }
        }

        await saveIntoAConflict(store)
        await store.send(.preview(.textSaveReloadTapped)) {
            $0.textContent = nil
            $0.textSaveError = nil
            $0.textSaveConflict = nil
            $0.textPhase = .loading
        }
        await store.receive(\.preview.textContentResponse.success) {
            $0.textPhase = .loaded
            $0.textContent = "theirs"
        }
    }
}
