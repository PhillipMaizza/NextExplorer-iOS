import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

@MainActor
@Suite(.isolatedDependencies)
struct InspectorFollowsItemTests {
    private let serverURL = URL(fileURLWithPath: "/")
    private let report = FileItem(
        name: SampleName.reportPDF,
        path: TestFolder.docs,
        dateModified: MockDate.date,
        size: 1,
        kind: TestKind.pdf
    )
    private let notes = FileItem(
        name: SampleName.notesText,
        path: TestFolder.docs,
        dateModified: MockDate.date,
        size: 1,
        kind: TestKind.text
    )
    private let renamedNotes = FileItem(
        name: "todo.txt",
        path: TestFolder.docs,
        dateModified: MockDate.date,
        size: 1,
        kind: TestKind.text
    )
    private let renamed = FileItem(
        name: "final.pdf",
        path: TestFolder.docs,
        dateModified: MockDate.date,
        size: 1,
        kind: TestKind.pdf
    )

    private func makeStore(
        showing item: FileItem,
        among items: [FileItem],
        configure: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<BrowseFeature> {
        var state = BrowseFeature.State(serverURL: serverURL, directoryPath: TestFolder.docs, title: TestFolder.docs)
        state.items = IdentifiedArray(uniqueElements: items)
        state.phase = .loaded
        state.infoItem = item
        state.infoPhase = .loaded
        return TestStore(initialState: state) {
            BrowseFeature()
        } withDependencies: {
            configure(&$0)
        }
    }

    @Test("Deleting the inspected item closes the inspector")
    func deletingTheInspectedItemClosesTheInspector() async {
        let store = makeStore(showing: report, among: [report, notes])

        await store
            .send(.delete(.deleteResponse(.success(BrowseFeature.DeleteResult(removedIDs: [TestPath.docsReportPDF])))))
        await store.receive(\.delete.delegate.deleted) {
            $0.items = [notes]
            $0.infoItem = nil
            $0.infoPhase = .idle
        }
        await store.receive(\.delegate.contentsChanged)
        await store.receive(.delegate(.removed))
    }

    @Test("Deleting another item keeps the inspector open on its item")
    func removingAnotherItemKeepsTheInspectorOpen() async {
        let store = makeStore(showing: report, among: [report, notes])

        await store
            .send(.delete(.deleteResponse(.success(BrowseFeature.DeleteResult(removedIDs: [TestPath.docsNotes])))))
        await store.receive(\.delete.delegate.deleted) {
            $0.items = [report]
        }
        await store.receive(\.delegate.contentsChanged)
        await store.receive(.delegate(.removed))
    }

    @Test("Renaming the inspected item repoints the inspector and loads the new path")
    func renamingTheInspectedItemRepointsTheInspector() async {
        let fetched = LockIsolated<[String]>([])
        let metadata = FileMetadata(
            path: "Docs/final.pdf",
            name: "final.pdf",
            kind: TestKind.pdf,
            size: 1,
            dateModified: MockDate.date,
            dateCreated: MockDate.date
        )
        let store = makeStore(showing: report, among: [report]) {
            $0.filesClient.fetchMetadata = { _, path in
                fetched.withValue { $0.append(path) }
                return metadata
            }
        }

        await store.send(.renameResponse(.success(BrowseFeature.RenameResult(
            originalID: TestPath.docsReportPDF,
            renamed: renamed
        )))) {
            $0.items = [renamed]
            $0.$undoStack.withLock { $0 = [FileUndoEntry(.renamed(renamed, previousName: SampleName.reportPDF))] }
            $0.infoItem = renamed
            $0.infoPhase = .loading
        }
        await store.receive(\.delegate.contentsChanged)
        await store.receive(.delegate(.renamed))
        await store.receive(\.inspector.infoMetadataResponse.success) {
            $0.infoPhase = .loaded
            $0.infoMetadata = metadata
        }
        #expect(fetched.value == ["Docs/final.pdf"])
    }

    @Test("Renaming an item the inspector is not showing leaves the inspector alone")
    func renamingAnotherItemKeepsTheInspector() async {
        let store = makeStore(showing: report, among: [report, notes])

        await store.send(.renameResponse(.success(BrowseFeature.RenameResult(
            originalID: TestPath.docsNotes,
            renamed: renamedNotes
        )))) {
            $0.items = [report, renamedNotes]
            $0.$undoStack.withLock { $0 = [FileUndoEntry(.renamed(renamedNotes, previousName: SampleName.notesText))] }
        }
        await store.receive(\.delegate.contentsChanged)
        await store.receive(.delegate(.renamed))
    }

    @Test("A selected row stays selected under its new name")
    func aRenamedSelectionStaysSelected() async {
        var state = BrowseFeature.State(serverURL: serverURL, directoryPath: TestFolder.docs, title: TestFolder.docs)
        state.items = [report, notes]
        state.selectedItemIDs = [report.id, notes.id]
        let store = TestStore(initialState: state) { BrowseFeature() }

        await store.send(.renameResponse(.success(BrowseFeature.RenameResult(
            originalID: notes.id,
            renamed: renamedNotes
        )))) {
            $0.items = [report, renamedNotes]
            $0.selectedItemIDs = [report.id, renamedNotes.id]
            $0.$undoStack.withLock { $0 = [FileUndoEntry(.renamed(renamedNotes, previousName: SampleName.notesText))] }
        }
        await store.receive(\.delegate.contentsChanged)
        await store.receive(.delegate(.renamed))
    }

    // MARK: The selection moves

    private nonisolated func metadata(of item: FileItem) -> FileMetadata {
        FileMetadata(
            path: item.id,
            name: item.name,
            kind: item.kind,
            size: item.size,
            dateModified: MockDate.date,
            dateCreated: MockDate.date
        )
    }

    @Test("An open inspector follows the selection to the new row, after the settle delay")
    func anOpenInspectorFollowsTheSelectionToTheNewRow() async {
        let clock = TestClock()
        let fetched = LockIsolated<[String]>([])
        let store = makeStore(showing: report, among: [report, notes]) {
            $0.continuousClock = clock
            $0.filesClient.fetchMetadata = { _, path in
                fetched.withValue { $0.append(path) }
                return metadata(of: notes)
            }
        }

        await store.send(.tableSelectionChanged([notes.id])) {
            $0.selectedItemIDs = [notes.id]
            $0.infoItem = notes
            $0.infoPhase = .loading
        }
        #expect(fetched.value.isEmpty)
        await clock.advance(by: BrowseFeature.Constants.inspectorFollowDelay)
        await store.receive(\.inspector.infoMetadataResponse.success) {
            $0.infoPhase = .loaded
            $0.infoMetadata = metadata(of: notes)
        }
        #expect(fetched.value == [TestPath.docsNotes])
    }

    @Test("Quick selection changes only load the row the selection settles on")
    func anInspectorFollowingQuickSelectionChangesOnlyLoadsTheRowItSettlesOn() async {
        let draft = FileItem(
            name: "draft.txt",
            path: TestFolder.docs,
            dateModified: MockDate.date,
            size: 1,
            kind: TestKind.text
        )
        let clock = TestClock()
        let fetched = LockIsolated<[String]>([])
        let store = makeStore(showing: report, among: [report, notes, draft]) {
            $0.continuousClock = clock
            $0.filesClient.fetchMetadata = { _, path in
                fetched.withValue { $0.append(path) }
                return metadata(of: draft)
            }
        }

        await store.send(.tableSelectionChanged([notes.id])) {
            $0.selectedItemIDs = [notes.id]
            $0.infoItem = notes
            $0.infoPhase = .loading
        }
        await store.send(.tableSelectionChanged([draft.id])) {
            $0.selectedItemIDs = [draft.id]
            $0.infoItem = draft
        }
        await clock.advance(by: BrowseFeature.Constants.inspectorFollowDelay)
        await store.receive(\.inspector.infoMetadataResponse.success) {
            $0.infoPhase = .loaded
            $0.infoMetadata = metadata(of: draft)
        }
        #expect(fetched.value == ["Docs/draft.txt"])
    }

    @Test("An open inspector follows a folder the app selects itself, as a new folder")
    func anOpenInspectorFollowsANewFolder() async {
        let folder = FileItem(
            name: TestFolder.archive,
            path: TestFolder.docs,
            dateModified: MockDate.date,
            size: 0,
            kind: FileItem.directoryKind
        )
        let usage = StorageUsage(path: folder.id, size: 30, free: 70, total: 100)
        let clock = TestClock()
        let store = makeStore(showing: report, among: [report]) {
            $0.continuousClock = clock
            $0.filesClient.fetchMetadata = { _, _ in metadata(of: folder) }
            $0.filesClient.fetchUsage = { _, _ in usage }
        }

        await store.send(.newItem(.newFolderResponse(.success(folder)))) {
            $0.$undoStack.withLock { $0 = [FileUndoEntry(.madeNew(folder))] }
        }
        await store.receive(\.newItem.delegate.created) {
            $0.items = [report, folder]
            $0.selectedItemIDs = [folder.id]
            $0.scrollTargetID = folder.id
            $0.createdFolderIDs = [folder.id]
            $0.infoItem = folder
            $0.infoPhase = .loading
        }
        await store.receive(\.delegate.contentsChanged)
        await clock.advance(by: BrowseFeature.Constants.inspectorFollowDelay)
        await store.receive(\.inspector.infoMetadataResponse.success) {
            $0.infoPhase = .loaded
            $0.infoMetadata = metadata(of: folder)
        }
        await store.receive(\.inspector.infoUsageResponse.success) {
            $0.infoUsage = usage
        }
    }

    @Test("A closed inspector stays closed when the selection moves")
    func aClosedInspectorStaysClosedWhenTheSelectionMoves() async {
        var state = BrowseFeature.State(serverURL: serverURL, directoryPath: TestFolder.docs, title: TestFolder.docs)
        state.items = [report, notes]
        state.selectedItemIDs = [report.id]
        let store = TestStore(initialState: state) {
            BrowseFeature()
        }

        await store.send(.tableSelectionChanged([notes.id])) {
            $0.selectedItemIDs = [notes.id]
        }
    }
}
