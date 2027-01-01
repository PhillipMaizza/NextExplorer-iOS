import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

private enum Constants {
    static let folder = BrowseFixtures.folder(TestFolder.reports, in: TestFolder.docs)
    static let file = BrowseFixtures.file(SampleName.notesText, in: TestFolder.docs)
    static let failure = FilesClientError.server(statusCode: 403)
}

@Suite(.isolatedDependencies)
@MainActor
struct BrowseNewItemFeatureTests {
    private func state(
        sheet: BrowseFeature.State.NameSheet? = nil,
        extensions: [String] = [],
        canCreate: Bool = true
    ) -> BrowseNewItemFeature.State {
        BrowseNewItemFeature.State(
            nameSheet: sheet,
            newFileServerExtensions: extensions,
            serverURL: BrowseTestSupport.serverURL,
            directoryPath: TestFolder.docs,
            creatable: canCreate ? [.newFolder, .newFile] : []
        )
    }

    @Test("A folder that refuses new items ignores the taps", arguments: [
        BrowseNewItemFeature.Action.newFolderTapped, .newFileTapped,
    ])
    func refusedTapsDoNothing(action: BrowseNewItemFeature.Action) async {
        let store = TestStore(initialState: state(canCreate: false)) { BrowseNewItemFeature() }

        await store.send(action)
    }

    @Test("Cancelling one sheet leaves the other one open")
    func cancellingTheOtherSheetKeepsThisOne() async {
        let store = TestStore(initialState: state(sheet: .newFolder)) { BrowseNewItemFeature() }

        await store.send(.newFileCancelled)
        await store.send(.newFolderCancelled) { $0.nameSheet = nil }
    }

    @Test("A name the editor cannot open never reaches the server", arguments: [TestFile.photo, TestFile.makefile, ""])
    func editorlessNamesAreRefused(name: String) async {
        let store = TestStore(initialState: state(sheet: .newFile)) { BrowseNewItemFeature() }

        await store.send(.newFileConfirmed(name))
    }

    @Test("A server extension makes its files creatable")
    func serverExtensionsAllowTheirFiles() async {
        let created = BrowseFixtures.file("query.sql", in: TestFolder.docs)
        let store = TestStore(initialState: state(sheet: .newFile, extensions: ["sql"])) {
            BrowseNewItemFeature()
        } withDependencies: {
            $0.filesClient.createFile = { _, _, _ in created }
        }

        await store.send(.newFileConfirmed("query.sql")) { $0.inFlight = .fileAction }
        await store.receive(\.newFileResponse.success) {
            $0.inFlight = []
            $0.nameSheet = nil
        }
        await store.receive(\.delegate.created)
    }

    @Test("A second create while one runs is ignored")
    func oneCreateAtATime() async {
        var initial = state(sheet: .newFolder)
        initial.inFlight = .fileAction
        let store = TestStore(initialState: initial) { BrowseNewItemFeature() }

        await store.send(.newFolderConfirmed("Reports"))
    }

    @Test("A created folder reports back without opening the editor, a created file opens it")
    func createdItemsReportBack() async {
        let store = TestStore(initialState: state()) { BrowseNewItemFeature() }

        await store.send(.newFolderResponse(.success(Constants.folder)))
        await store.receive(.delegate(.created(Constants.folder, opensEditor: false)))
        await store.send(.newFileResponse(.success(Constants.file)))
        await store.receive(.delegate(.created(Constants.file, opensEditor: true)))
    }

    @Test("A failed create frees the work slot, keeps the sheet and reports the error")
    func failureKeepsTheSheet() async {
        var initial = state(sheet: .newFolder)
        initial.inFlight = .fileAction
        let store = TestStore(initialState: initial) { BrowseNewItemFeature() }

        await store.send(.newFolderResponse(.failure(Constants.failure))) { $0.inFlight = [] }
        await store.receive(.delegate(.failed(Constants.failure)))
    }

    @Test("Tapping New File opens the sheet and loads the server's editor types, cancelling closes it")
    func newFileTapLoadsExtensions() async {
        let store = TestStore(initialState: state()) {
            BrowseNewItemFeature()
        } withDependencies: {
            $0.filesClient.serverFeatures = { _ in ServerFeatures(editorExtensions: ["sql"]) }
        }

        await store.send(.newFileTapped) { $0.nameSheet = .newFile }
        await store.receive(\.newFileExtensionsLoaded) { $0.newFileServerExtensions = ["sql"] }
        await store.send(.newFileCancelled) { $0.nameSheet = nil }
    }

    @Test("Cancelling the sheet stops the extension fetch that is still running")
    func cancellingStopsTheFetch() async {
        let gate = AsyncGate()
        let store = TestStore(initialState: state()) {
            BrowseNewItemFeature()
        } withDependencies: {
            $0.filesClient.serverFeatures = { _ in
                try await gate.wait()
                return ServerFeatures(editorExtensions: ["sql"])
            }
        }

        await store.send(.newFileTapped) { $0.nameSheet = .newFile }
        await store.send(.newFileCancelled) { $0.nameSheet = nil }
        gate.open()
    }

    @Test("A failed or empty extension answer leaves the built in types")
    func missingExtensionsAreIgnored() async {
        let store = TestStore(initialState: state()) {
            BrowseNewItemFeature()
        } withDependencies: {
            $0.filesClient.serverFeatures = { _ in ServerFeatures(editorExtensions: []) }
        }

        await store.send(.newFileTapped) { $0.nameSheet = .newFile }
        await store.finish()
    }

    @Test("Tapping New Folder opens its sheet, a blank name closes it without calling the server")
    func blankFolderNameCloses() async {
        let store = TestStore(initialState: state()) { BrowseNewItemFeature() }

        await store.send(.newFolderTapped) { $0.nameSheet = .newFolder }
        await store.send(.newFolderConfirmed("   ")) { $0.nameSheet = nil }
    }

    @Test("A folder name is trimmed, sent with its parent path, and answered with the created folder")
    func folderCreateRoundTrip() async {
        let requested = LockIsolated<[String]>([])
        let store = TestStore(initialState: state(sheet: .newFolder)) {
            BrowseNewItemFeature()
        } withDependencies: {
            $0.filesClient.createFolder = { _, path, name in
                requested.withValue { $0.append("\(path)/\(name)") }
                return Constants.folder
            }
        }

        await store.send(.newFolderConfirmed("  Reports  ")) { $0.inFlight = .fileAction }
        await store.receive(\.newFolderResponse.success) {
            $0.inFlight = []
            $0.nameSheet = nil
        }
        await store.receive(\.delegate.created)
        #expect(requested.value == [TestPath.docsReports])
    }

    @Test("A failed create reports the server error and keeps the sheet")
    func failedCreates() async {
        let store = TestStore(initialState: state(sheet: .newFile, extensions: [])) {
            BrowseNewItemFeature()
        } withDependencies: {
            $0.filesClient.createFile = { _, _, _ in throw Constants.failure }
        }

        await store.send(.newFileConfirmed("notes.md")) { $0.inFlight = .fileAction }
        await store.receive(\.newFileResponse.failure) { $0.inFlight = [] }
        await store.receive(\.delegate.failed)
    }

    @Test("A failed extension fetch leaves the built in types and the sheet open")
    func failedExtensionFetchIsIgnored() async {
        let store = TestStore(initialState: state()) {
            BrowseNewItemFeature()
        } withDependencies: {
            $0.filesClient.serverFeatures = { _ in throw Constants.failure }
        }

        await store.send(.newFileTapped) { $0.nameSheet = .newFile }
        await store.finish()
    }

    @Test("Cancelling New File leaves an open New Folder sheet alone")
    func cancellingNewFileKeepsTheFolderSheet() async {
        let store = TestStore(initialState: state(sheet: .newFolder)) { BrowseNewItemFeature() }

        await store.send(.newFileCancelled)
    }

    @Test("A second file create while one runs is ignored, and the delegate does nothing by itself")
    func oneFileCreateAtATime() async {
        var initial = state(sheet: .newFile)
        initial.inFlight = .fileAction
        let store = TestStore(initialState: initial) { BrowseNewItemFeature() }

        await store.send(.newFileConfirmed("notes.md"))
        await store.send(.delegate(.failed(Constants.failure)))
    }
}
