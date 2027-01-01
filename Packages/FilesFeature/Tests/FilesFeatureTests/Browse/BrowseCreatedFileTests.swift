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
struct BrowseCreatedFileTests {
    private static func docsWithNewFileSheet() -> BrowseFeature.State {
        var state = BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs)
        state.newItem.nameSheet = .newFile
        return state
    }

    @Test("A created file is listed, recorded for undo, and opened in the editor once the sheet has closed")
    func newFileConfirmedCreatesTheFileAndOpensIt() async {
        let created = BrowseFixtures.file(SampleName.notesText, in: TestFolder.docs)
        let requested = LockIsolated<[String]>([])
        let (gate, clock) = (AsyncGate(), TestClock())
        let store = BrowseFixtures.store(Self.docsWithNewFileSheet()) {
            installGatedCreateFile(&$0, created: created, requested: requested, gate: gate, clock: clock)
        }

        await store.send(.newFileConfirmed("  notes.txt  "))
        await store.receive(\.newItem.createFile) {
            $0.isPerformingFileAction = true
            $0.newItem.isCreating = true
        }
        gate.open()
        await store.receive(\.newItem.newFileResponse.success) {
            $0.isPerformingFileAction = false
            $0.newItem.isCreating = false
            $0.newItem.nameSheet = nil
            $0.$undoStack.withLock { $0.record(FileUndoEntry(.madeNew(created))) }
        }
        await store.receive(\.newItem.delegate.created) {
            $0.items = [created]
            $0.selectedItemIDs = [created.id]
            $0.scrollTargetID = created.id
        }
        await store.receive(\.preview.fileCreated) {
            $0.preview.newlyCreatedFileID = created.id
        }
        await store.receive(\.delegate.contentsChanged)
        await clock.advance(by: .milliseconds(349))
        await store.send(.scrollTargetShown) { $0.scrollTargetID = nil }
        await clock.advance(by: .milliseconds(1))
        await receiveOpenedThenClosed(store, created)
        #expect(requested.value == [TestPath.docsNotes])
    }

    private func receiveOpenedThenClosed(_ store: TestStoreOf<BrowseFeature>, _ created: FileItem) async {
        await store.receive(.rowButtonTapped(created))
        await store.receive(\.preview.opened) {
            $0.preview.previewItem = created
            $0.preview.textPhase = .loading
        }
        await store.receive(\.preview.textContentResponse.success) {
            $0.preview.textPhase = .loaded
            $0.preview.textContent = ""
        }
        await store.send(.previewDismissed)
        await store.receive(\.preview.dismissed) {
            $0.preview.newlyCreatedFileID = nil
            $0.preview.previewItem = nil
            $0.preview.textPhase = .idle
            $0.preview.textContent = nil
        }
        await store.receive(\.preview.delegate.closed)
        await store.receive(.delegate(.previewClosed))
    }
}

private func installGatedCreateFile(
    _ deps: inout DependencyValues,
    created: FileItem,
    requested: LockIsolated<[String]>,
    gate: AsyncGate,
    clock: TestClock<Duration>
) {
    deps.continuousClock = clock
    deps.filesClient.createFile = { _, path, name in
        requested.withValue { $0.append("\(path)/\(name)") }
        try await gate.wait()
        return created
    }
    deps.filesClient.fetchTextContent = { _, _ in EditorText("") }
}
