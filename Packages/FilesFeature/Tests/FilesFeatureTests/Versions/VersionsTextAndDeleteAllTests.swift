import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

@MainActor
@Suite(.isolatedDependencies)
struct VersionsTextAndDeleteAllTests {
    private let serverURL = URL(string: TestHost.exampleURLString)!
    private let item = VersionsFeatureTests.file(TestFile.aText)

    private func state(dialog: VersionsDialog? = nil) -> VersionsFeature.State {
        var state = VersionsFeature.State()
        state.item = item
        state.serverURL = serverURL
        state.account = "demo"
        state.dialog = dialog
        return state
    }

    private var preview: VersionTextPreview {
        VersionTextPreview(id: "v1", title: "First", content: "hello", isTruncated: false)
    }

    @Test("A loaded text version opens in the text dialog and clears an earlier error")
    func loadedTextOpensTheTextDialog() async {
        var initial = state()
        initial.errorMessage = "old"
        let store = TestStore(initialState: initial) { VersionsFeature() }

        await store.send(.textLoaded(preview, fileID: item.id)) {
            $0.errorMessage = nil
            $0.dialog = .text(preview)
        }
    }

    @Test("A text that loads after the user moved to another file is dropped")
    func staleTextIsDropped() async {
        let store = TestStore(initialState: state()) { VersionsFeature() }

        await store.send(.textLoaded(preview, fileID: "elsewhere"))
        await store.send(.textFailed("Nope", fileID: "elsewhere"))
    }

    @Test("A text that fails to load shows its message on the file it was asked for")
    func failedTextShowsItsMessage() async {
        let store = TestStore(initialState: state()) { VersionsFeature() }

        await store.send(.textFailed("Nope", fileID: item.id)) { $0.errorMessage = "Nope" }
    }

    @Test("Confirming Delete All removes every version on the server and closes the dialog")
    func confirmingDeleteAllDeletesEveryVersion() async {
        let calls = LockIsolated<[String]>([])
        let store = TestStore(initialState: state(dialog: .deleteAll)) {
            VersionsFeature()
        } withDependencies: {
            $0.filesClient.deleteVersions = { _, path, versions, deletesAll in
                calls.withValue { $0.append("\(path):\(versions.count):\(deletesAll)") }
            }
            $0.filesClient.fetchVersions = { _, path in VersionsFeatureTests.history(for: path) }
        }

        await store.send(.deleteAllConfirmed) { $0.dialog = nil }
        await store.receive(\.changeRefreshed) { $0.histories[item.id] = VersionsFeatureTests.history(for: item.id) }

        #expect(calls.value == ["\(item.id):0:true"])
    }
}
