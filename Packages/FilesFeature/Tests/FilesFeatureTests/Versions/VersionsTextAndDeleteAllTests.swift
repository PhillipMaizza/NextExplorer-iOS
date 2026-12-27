import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FolderPickerFeature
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
        state.account = TestUser.demo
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
        await store.send(.textFailed(TestFailure.nope, fileID: "elsewhere"))
    }

    @Test("A text that fails to load shows its message on the file it was asked for")
    func failedTextShowsItsMessage() async {
        let store = TestStore(initialState: state()) { VersionsFeature() }

        await store.send(.textFailed(TestFailure.nope, fileID: item.id)) { $0.errorMessage = TestFailure.nope }
    }

    @Test("Confirming Delete All removes the versions it asked about and closes the dialog")
    func confirmingDeleteAllDeletesTheVersionsShown() async {
        let calls = LockIsolated<[String]>([])
        let versionIDs = [TestETag.first, TestETag.second]
        let store = TestStore(initialState: state(dialog: .deleteAll(versionIDs))) {
            VersionsFeature()
        } withDependencies: {
            $0.filesClient.deleteVersions = { _, path, versions in
                calls.withValue { $0.append(path); $0 += versions }
            }
            $0.filesClient.fetchVersions = { _, path in VersionsFeatureTests.history(for: path) }
        }

        await store.send(.deleteAllConfirmed) { $0.dialog = nil }
        await store.receive(\.changeRefreshed) { $0.histories[item.id] = VersionsFeatureTests.history(for: item.id) }

        #expect(calls.value == [item.id] + versionIDs)
    }
}

extension VersionsTextAndDeleteAllTests {
    @Test("A version saved while Delete All asks is not deleted")
    func deleteAllLeavesAVersionThatWasNotShown() async {
        let shown = VersionsFeatureTests.history(for: item.id)
        let server = LockIsolated(shown.versions.map(\.id))
        var initial = state()
        initial.histories[item.id] = shown
        let store = TestStore(initialState: initial) {
            VersionsFeature()
        } withDependencies: {
            $0.filesClient.deleteVersions = { _, _, ids in
                server.withValue { kept in kept.removeAll { ids.contains($0) } }
            }
            $0.filesClient.fetchVersions = { _, _ in throw FilesClientError.offline }
        }

        await store.send(.deleteAllButtonTapped) { $0.dialog = .deleteAll(shown.versions.map(\.id)) }
        server.withValue { $0.append(VersionsFeatureTests.sampleVersion.id) }
        await store.send(.deleteAllConfirmed) { $0.dialog = nil }
        await store.receive(\.changeRefreshed)

        #expect(server.value == [VersionsFeatureTests.sampleVersion.id])
    }

    @Test("A confirmation asked about one file is not carried over to the next")
    func loadingAnotherFileDropsTheDialogAndThePicker() async {
        let next = VersionsFeatureTests.file(TestFile.bText)
        var initial = state(dialog: .deleteAll([TestETag.first]))
        initial.replacePicker = DestinationPickerFeature.State(serverURL: serverURL, replacing: item)
        let store = TestStore(initialState: initial) {
            VersionsFeature()
        } withDependencies: {
            $0.filesClient.serverFeatures = { _ in throw FilesClientError.offline }
            $0.filesClient.fetchVersions = { _, _ in throw FilesClientError.offline }
        }

        await store.send(.loadRequested(item: next, serverURL: serverURL, account: TestUser.demo)) {
            $0.item = next
            $0.dialog = nil
            $0.replacePicker = nil
        }
        await store.receive(\.historyFailed) { $0.failedLoads = [next.id] }
    }

    @Test("Asking to delete one version or all of them opens that confirmation, and nothing is deleted yet")
    func deleteButtonsOnlyAsk() async {
        let calls = LockIsolated(0)
        var initial = state()
        let history = VersionsFeatureTests.history(for: item.id)
        initial.histories[item.id] = history
        let store = TestStore(initialState: initial) {
            VersionsFeature()
        } withDependencies: {
            $0.filesClient.deleteVersions = { _, _, _ in calls.withValue { $0 += 1 } }
        }

        await store.send(.deleteButtonTapped(VersionsFeatureTests.sampleVersion)) {
            $0.dialog = .delete(VersionsFeatureTests.sampleVersion)
        }
        await store.send(.deleteAllButtonTapped) { $0.dialog = .deleteAll(history.versions.map(\.id)) }
        #expect(calls.value == 0)
    }
}
